# Lago de datos de un entorno (dev o prod): buckets, catálogo Glue, workgroup de Athena y el rol
# que usa el pipeline de ingesta. El entorno se elige con -var-file=../envs/<entorno>.tfvars y
# -backend-config=../envs/<entorno>.backend.hcl.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Configuración parcial: el bucket y la clave vienen de envs/<entorno>.backend.hcl
  backend "s3" {}
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      proyecto   = "o3c"
      entorno    = var.entorno
      gestionado = "terraform"
    }
  }
}

data "aws_caller_identity" "actual" {}

locals {
  cuenta   = data.aws_caller_identity.actual.account_id
  prefijo  = "o3c-${var.entorno}"
  bd_glue  = "o3c_${var.entorno}"
  b_lago   = "${local.prefijo}-lago-${local.cuenta}"
  b_athena = "${local.prefijo}-athena-${local.cuenta}"

  # Proveedor OIDC creado en infra/bootstrap
  oidc_provider_arn = "arn:aws:iam::${local.cuenta}:oidc-provider/token.actions.githubusercontent.com"

  # Environment de GitHub desde el que corre la ingesta de este entorno
  env_ingesta = var.entorno == "prod" ? "ingesta-prod" : "dev"
}

# --- Bucket del lago: bronze, silver y gold son prefijos ---

resource "aws_s3_bucket" "lago" {
  bucket = local.b_lago
}

resource "aws_s3_bucket_public_access_block" "lago" {
  bucket                  = aws_s3_bucket.lago.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# El versionado protege bronze (que debe ser inmutable) y permite recuperar errores.
resource "aws_s3_bucket_versioning" "lago" {
  bucket = aws_s3_bucket.lago.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "lago" {
  bucket = aws_s3_bucket.lago.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "lago" {
  bucket = aws_s3_bucket.lago.id

  rule {
    id     = "bronze-a-almacenamiento-frio"
    status = "Enabled"

    filter {
      prefix = "bronze/"
    }

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 365
      storage_class = "GLACIER_IR"
    }
  }

  rule {
    id     = "silver-versiones-antiguas"
    status = "Enabled"

    filter {
      prefix = "silver/"
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "gold-versiones-antiguas"
    status = "Enabled"

    filter {
      prefix = "gold/"
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "limpiar-cargas-incompletas"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# --- Resultados de Athena ---

resource "aws_s3_bucket" "athena" {
  bucket = local.b_athena
}

resource "aws_s3_bucket_public_access_block" "athena" {
  bucket                  = aws_s3_bucket.athena.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "athena" {
  bucket = aws_s3_bucket.athena.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "athena" {
  bucket = aws_s3_bucket.athena.id

  rule {
    id     = "expirar-resultados"
    status = "Enabled"

    filter {}

    expiration {
      days = 7
    }
  }
}

# --- Catálogo y consultas ---

resource "aws_glue_catalog_database" "lago" {
  name = local.bd_glue
}

resource "aws_athena_workgroup" "lago" {
  name = local.prefijo

  configuration {
    enforce_workgroup_configuration = true
    bytes_scanned_cutoff_per_query  = 1073741824 # 1 GB por consulta

    result_configuration {
      output_location = "s3://${local.b_athena}/resultados/"

      encryption_configuration {
        encryption_option = "SSE_S3"
      }
    }
  }
}

# --- Rol de la ingesta (GitHub Actions por OIDC) ---

data "aws_iam_policy_document" "ingesta" {
  statement {
    sid       = "ListarLago"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = ["arn:aws:s3:::${local.b_lago}"]
  }

  statement {
    sid       = "EscribirLago"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::${local.b_lago}/*"]
  }

  statement {
    sid = "CatalogoGlue"
    actions = [
      "glue:GetDatabase",
      "glue:GetTable",
      "glue:GetTables",
      "glue:CreateTable",
      "glue:UpdateTable",
      "glue:GetPartition",
      "glue:GetPartitions",
      "glue:BatchGetPartition",
      "glue:CreatePartition",
      "glue:BatchCreatePartition",
      "glue:UpdatePartition",
      "glue:BatchUpdatePartition",
      "glue:DeletePartition",
      "glue:BatchDeletePartition",
    ]
    resources = [
      "arn:aws:glue:${var.region}:${local.cuenta}:catalog",
      "arn:aws:glue:${var.region}:${local.cuenta}:database/${local.bd_glue}",
      "arn:aws:glue:${var.region}:${local.cuenta}:table/${local.bd_glue}/*",
    ]
  }
}

module "rol_ingesta" {
  source = "../modules/github-oidc-role"

  nombre            = "${local.prefijo}-ingesta"
  oidc_provider_arn = local.oidc_provider_arn
  subs              = ["repo:${var.repo}:environment:${local.env_ingesta}"]
}

resource "aws_iam_role_policy" "ingesta" {
  name   = "ingesta"
  role   = module.rol_ingesta.nombre
  policy = data.aws_iam_policy_document.ingesta.json
}
