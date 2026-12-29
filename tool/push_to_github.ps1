$ErrorActionPreference = 'Stop'
$repo = 'https://github.com/wahhidict/zawaj-app.git'

# The downloadable source archive intentionally omits .git. Initialize it here.
if (-not (Test-Path '.git')) {
  git init -b main
  if ($LASTEXITCODE -ne 0) { throw 'Could not initialize the local Git repository.' }
}

$remotes = @(git remote)
if ($remotes -contains 'origin') {
  git remote set-url origin $repo
} else {
  git remote add origin $repo
}
if ($LASTEXITCODE -ne 0) { throw 'Could not configure the GitHub remote.' }

if (-not (git config user.name)) {
  git config user.name 'Mawadda App'
}
if (-not (git config user.email)) {
  git config user.email 'noreply@github.com'
}

git add -A
if ($LASTEXITCODE -ne 0) { throw 'Could not stage project files.' }
git diff --cached --quiet
if ($LASTEXITCODE -eq 1) {
  git commit -m 'Upload Mawadda Flutter MVP'
  if ($LASTEXITCODE -ne 0) { throw 'Could not create the Git commit.' }
}

git push -u origin main
if ($LASTEXITCODE -ne 0) {
  throw 'GitHub push failed. Ensure the repository is empty and Git Credential Manager is signed in to the correct account.'
}
