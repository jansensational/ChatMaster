# Publishing Chat Master

Pushing a version tag to GitHub runs `.github/workflows/release.yml`, which builds the zip and uploads it to CurseForge and Wago (and WoWInterface if you add it). Players who installed it through the CurseForge or Wago app then get the update automatically.

## One-time setup

### 1. GitHub (with GitHub Desktop)
This folder is already a Git repository with a first commit ("Chat Master 1.6.0").
1. In GitHub Desktop: **File > Add local repository**, choose this `ChatMaster` folder.
2. Click **Publish repository**. Public or private both work for uploading to CurseForge; a public repo also lets players see the GitHub releases.
3. On github.com, in the new repository: **Settings > Actions > General > Workflow permissions** → choose **Read and write permissions** and save. Without it the GitHub release step fails with "Resource not accessible by integration".

GitHub Desktop has its own copy of Git that PowerShell can't see by name. The commands below use it through this shortcut (paste it once per PowerShell window; adjust `app-3.7.0` if Desktop updates):
```powershell
$git = (Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" | Sort-Object FullName | Select-Object -Last 1).FullName
```

### 2. CurseForge
1. Create a World of Warcraft project at [authors.curseforge.com](https://authors.curseforge.com). New projects are reviewed before they go live.
2. Find the **Project ID** in the "About Project" box and add this line to `ChatMaster.toc` (under `## Version`):
   ```
   ## X-Curse-Project-ID: 123456
   ```
3. Create an API token at [legacy.curseforge.com/account/api-tokens](https://legacy.curseforge.com/account/api-tokens).
4. On GitHub: **Settings > Secrets and variables > Actions > New repository secret**, name `CF_API_KEY`, value the token.

### 3. Wago (optional, but the Wago app is popular)
1. Create the project in the [Wago developer dashboard](https://addons.wago.io/developers) and copy its ID into the TOC:
   ```
   ## X-Wago-ID: AbCdEf12
   ```
2. Make an API token there and add it as the GitHub secret `WAGO_API_TOKEN`.

Any site whose ID or token is missing is simply skipped; the GitHub release (with the zip attached) is always made.

## Every release

1. Write what changed at the top of `CHANGELOG.md` under a new `## 1.6.1` heading. Keep the comment request as the last line of the file (below the oldest version). It names no download sites on purpose: Wago's Developer Agreement forbids promoting another brand or service on its pages, and the same changelog is posted to both sites.
2. In GitHub Desktop: commit the changes and click **Push origin**.
3. Tag the release and push the tag (with `$git` set as above):
   ```powershell
   cd "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\ChatMaster"
   & $git tag -a v1.6.1 -m "v1.6.1"
   & $git push origin v1.6.1
   ```
4. Watch it run under the repository's **Actions** tab. When it's green, the new file is on CurseForge / Wago.

Use annotated tags (`tag -a`, as above): the packager reads them for the version and the changelog. That's why the tag step uses the command line rather than GitHub Desktop's "Create Tag".

## Notes

- `## Version: @project-version@` in the TOC is filled in from the tag when packaging. Your own working copy in the AddOns folder shows `@project-version@` in game; that's expected.
- `## Interface: 16001` is what marks the upload as a WoW: Forever file. When Forever gets a new interface number, update it there.
- Don't also install Chat Master from CurseForge on this PC: it would overwrite this working folder (and its `.git`).
- Files listed under `ignore:` in `.pkgmeta` (README, PUBLISHING, .github) and dotfiles are left out of the zip.
