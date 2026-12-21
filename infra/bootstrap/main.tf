# Base de la cuenta AWS. Se aplica UNA vez, a mano, con un usuario administrador.
# Crea: bucket de estado de Terraform, proveedor OIDC de GitHub, roles de los pipelines
# de infraestructura y alertas de presupuesto. Ver infra/README.md.
#
# La primera ejecución usa estado local. Después se migra al bucket que crea este mismo código
# (ver infra/README.md, sección "Migrar el estado del bootstrap").

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      proyecto   = "o3c"
      capa       = "bootstrap"
      gestionado = "terraform"
    }
  }
}

data "aws_caller_identity" "actual" {}

locals {
  cuenta        = data.aws_caller_identity.actual.account_id
  bucket_estado = "o3c-tfstate-${local.cuenta}"
}

# --- Estado de Terraform ---

resource "aws_s3_bucket" "estado" {
  bucket = local.bucket_estado

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "estado" {
  bucket                  = aws_s3_bucket.estado.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "estado" {
  bucket = aws_s3_bucket.estado.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Cifrado con llave administrada por AWS (SSE-S3). Una llave propia (KMS) se evalúa solo
# ante un requisito de auditoría.
resource "aws_s3_bucket_server_side_encryption_configuration" "estado" {
  bucket = aws_s3_bucket.estado.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "estado" {
  bucket = aws_s3_bucket.estado.id

  rule {
    id     = "versiones-antiguas"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# --- Proveedor OIDC de GitHub ---

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# --- Roles de los pipelines de infraestructura ---

# Plan en los PR: solo lectura.
module "rol_plan" {
  source = "../modules/github-oidc-role"

  nombre                = "o3c-tf-plan"
  oidc_provider_arn     = aws_iam_openid_connect_provider.github.arn
  subs                  = ["repo:${var.repo}:pull_request"]
  politicas_gestionadas = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
}

# Apply a producción: solo desde el environment infra-prod (rama main y aprobación manual).
# Tiene permisos amplios porque Terraform debe poder crear roles y recursos. La protección
# está en la confianza (environment aprobado) y no en el alcance de la política.
module "rol_apply_prod" {
  source = "../modules/github-oidc-role"

  nombre                = "o3c-tf-apply"
  oidc_provider_arn     = aws_iam_openid_connect_provider.github.arn
  subs                  = ["repo:${var.repo}:environment:infra-prod"]
  politicas_gestionadas = ["arn:aws:iam::aws:policy/AdministratorAccess"]
}

# Apply a dev: cualquier rama, pero limitado a recursos con prefijo o3c-dev- y a su estado.
module "rol_apply_dev" {
  source = "../modules/github-oidc-role"

  nombre            = "o3c-dev-tf-apply"
  oidc_provider_arn = aws_iam_openid_connect_provider.github.arn
  subs              = ["repo:${var.repo}:environment:dev"]
}

data "aws_iam_policy_document" "apply_dev" {
  statement {
    sid       = "S3Dev"
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::o3c-dev-*", "arn:aws:s3:::o3c-dev-*/*"]
  }

  statement {
    sid     = "EstadoDev"
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [
      "arn:aws:s3:::${local.bucket_estado}/lago/dev.tfstate",
      "arn:aws:s3:::${local.bucket_estado}/lago/dev.tfstate.tflock",
    ]
  }

  statement {
    sid       = "ListaEstadoDev"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${local.bucket_estado}"]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["lago/dev.tfstate*"]
    }
  }

  statement {
    sid = "RolesDev"
    actions = [
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:PutRolePolicy",
      "iam:GetRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListRoleTags",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
    ]
    resources = ["arn:aws:iam::${local.cuenta}:role/o3c-dev-*"]
  }

  statement {
    sid     = "GlueDev"
    actions = ["glue:*"]
    resources = [
      "arn:aws:glue:${var.region}:${local.cuenta}:catalog",
      "arn:aws:glue:${var.region}:${local.cuenta}:database/o3c_dev",
      "arn:aws:glue:${var.region}:${local.cuenta}:table/o3c_dev/*",
    ]
  }

  statement {
    sid       = "AthenaDev"
    actions   = ["athena:*"]
    resources = ["arn:aws:athena:${var.region}:${local.cuenta}:workgroup/o3c-dev"]
  }
}

resource "aws_iam_role_policy" "apply_dev" {
  name   = "apply-dev"
  role   = module.rol_apply_dev.nombre
  policy = data.aws_iam_policy_document.apply_dev.json
}

# --- Presupuesto ---

resource "aws_budgets_budget" "mensual" {
  name         = "o3c-mensual"
  budget_type  = "COST"
  limit_amount = "60"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = [25, 40, 60]

    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "ABSOLUTE_VALUE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = var.alertas_email
    }
  }
}
