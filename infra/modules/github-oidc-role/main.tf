# Rol de AWS que GitHub Actions puede asumir por OIDC, sin llaves.
# La confianza se limita a los valores de "sub" indicados (repositorio + environment o PR).
# Las políticas propias se adjuntan fuera del módulo con aws_iam_role_policy sobre el output "nombre".

data "aws_iam_policy_document" "confianza" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = var.subs
    }
  }
}

resource "aws_iam_role" "this" {
  name               = var.nombre
  assume_role_policy = data.aws_iam_policy_document.confianza.json
}

resource "aws_iam_role_policy_attachment" "gestionadas" {
  for_each   = toset(var.politicas_gestionadas)
  role       = aws_iam_role.this.name
  policy_arn = each.value
}
