<<<<<<< HEAD
# Rithish | From Code to Cloud

Static, dependency-free portfolio with a Canvas projected-3D animated pipeline, theme switch, five case studies, simulated terminal and deployment/monitoring, public GitHub API activity and a Cognito-protected JSON content editor. The static implementation deliberately avoids a Node build and third-party animation libraries. The contact form opens an email client; it does not send email from AWS. No analytics tracking is enabled. Photo/document replacement is via source files and CI, not the admin editor. Blog and certification sections start empty. No live cloud resources are operated by the playground.

## Local preview (Windows PowerShell)
1. Extract ZIP and open the `rithish-portfolio` directory in VS Code.
2. Install Python 3 if needed. Run `python -m http.server 8000 --directory public`.
3. Open http://localhost:8000. Admin sign-in requires deployed infrastructure. Stop with Ctrl+C.
4. Run `node --check public/app.js`, `node --check public/admin.js`, `python -m unittest discover -s tests`.

## AWS deployment
Prerequisites: AWS CLI v2, Terraform >=1.6, AWS credentials with provisioning permissions, registered domain rithish.co.in and a public Route 53 hosted zone for it. Verify domain ownership first. If using an existing DNS zone, preserve existing records (especially email), and import or reconcile conflicting records before apply. Set a billing budget; Route 53, CloudFront, DynamoDB, Cognito and other services can incur charges. Do not commit credentials or state.

1. Create or locate the public Route 53 zone and configure the registrar's nameservers to match. If domain already uses Route 53, reuse its zone. Wait for DNS propagation.
2. In IAM, create or reuse the GitHub OIDC provider `https://token.actions.githubusercontent.com`, audience `sts.amazonaws.com`. Copy its ARN. Create a private GitHub repository named `rithish-portfolio` (or change github_repo below). Review public assets before publishing; phone removed from the included document copies.
3. In `infra`, create `terraform.tfvars` with:
   ```hcl
   zone_id = "YOUR_PUBLIC_HOSTED_ZONE_ID"
   github_repo = "dugutarithish/rithish-portfolio"
   github_oidc_arn = "arn:aws:iam::YOUR_ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com"
   ```
4. Run `aws sts get-caller-identity`, `terraform init`, `terraform fmt`, `terraform validate`, `terraform plan -out=tfplan`, review plan, then `terraform apply tfplan`. ACM DNS validation and CloudFront may take time. Terraform uses us-east-1 for the certificate and backend. Local state is used initially; protect and back it up or migrate to an encrypted remote backend before team use.
5. Read `terraform output -raw bucket`, `terraform output -raw distribution`, `terraform output -raw deploy_role`, `terraform output -json config`, `terraform output -raw pool_id`. In GitHub Settings > Secrets and variables > Actions > Variables create SITE_BUCKET, DISTRIBUTION_ID, AWS_DEPLOY_ROLE, PORTFOLIO_CONFIG (the JSON object from config output). These are public identifiers, not secrets.
6. Create the administrator in Cognito (console or CLI):
   ```sh
   aws cognito-idp admin-create-user --region us-east-1 --user-pool-id YOUR_POOL_ID --username YOUR_ADMIN_USERNAME --user-attributes Name=email,Value=dugutarithishkumar@gmail.com
   aws cognito-idp admin-add-user-to-group --region us-east-1 --user-pool-id YOUR_POOL_ID --username YOUR_ADMIN_USERNAME --group-name admins
   ```
   Use the temporary password from Cognito and enroll TOTP MFA during first sign-in. Do not commit passwords. Public signup is disabled.
7. From project root, initialize Git, commit, set main and push to your private repository. The included workflow checks source, assumes the scoped AWS role via OIDC, uploads public files and invalidates CloudFront. No static AWS access keys are needed. Infrastructure updates remain manual Terraform operations.
8. Visit https://rithish.co.in and https://rithish.co.in/admin.html. Test login, MFA, content save, public reload, and unauthenticated PUT rejection. Verify resume/CV downloads, mobile layout and GitHub links. The admin editor stores published JSON in DynamoDB; edits override content.json until the DynamoDB item is removed. Update static documents/photo in public/assets and push. Never store secrets in the content editor.

## Operations
- To change the default project list or text, edit public/content.json; if an admin override exists, update it through admin instead.
- To replace resume/CV, update the four public files after removing private phone numbers and verifying PDF output.
- Monitor Lambda/API logs and AWS billing. Add AWS WAF, alerting and analytics if required. Before deleting resources, back up content and empty the site bucket; review terraform destroy carefully, especially DNS.
- The included code has local syntax/content checks only; AWS provisioning, Cognito integration and browser behavior require real environment testing. Domain ownership and availability are not verified. This is not a security audit.

## V2 visual refresh
The public frontend now includes grouped skills, scroll reveals, active navigation, reading progress, a personal philosophy section, and refined responsive cards. Notes and certifications remain hidden. The original AWS infrastructure and admin implementation are unchanged. Local preview: `python3 -m http.server 8000 --directory public` from the project root.
=======
# rithish-portfolio-v2
>>>>>>> 41cc323f0daf4237f08282b175399bb1e49c6360
