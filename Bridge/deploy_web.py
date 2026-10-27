# Publie la version web (Cloud/web, faite par build_web.py) sur GitHub Pages : dépôt public gechar/GuildTool-releases,
# branche gh-pages, dans un dossier au nom aléatoire (SLUG). Le site n'est lié nulle part et demande aux moteurs de
# recherche de ne pas l'indexer (robots.txt, noindex) : seul le lien y mène. Les données de la guilde restent protégées
# par la connexion Discord (Supabase), comme dans l'exe.
#   python package_addon.py && python build_web.py && python deploy_web.py
import os
import shutil
import subprocess

SLUG = "app-6b0251dfd276"
REPO = "https://github.com/gechar/GuildTool-releases.git"
URL = "https://gechar.github.io/GuildTool-releases/%s/" % SLUG
GIT = r"C:\Program Files\Git\cmd\git.exe"
# copie de travail HORS du dossier du jeu (l'agent Battle.net vérifie tout le dossier du jeu, voir BATTLENET_GIT_ISSUE.md)
WORK = os.path.join(os.path.expanduser("~"), "dev", "GuildTool-web")
WEB = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Cloud", "web")
AUTHOR = ["-c", "user.name=Badboi", "-c", "user.email=36154444+gechar@users.noreply.github.com"]
HIDDEN = ('<!doctype html><meta charset="utf-8"><meta name="robots" content="noindex, nofollow"><title>Guild Tool</title>'
          '<body style="background:#1e1f24"></body>\n')


def git(*args, check=True):
    return subprocess.run([GIT, *AUTHOR, *args], cwd=WORK, check=check, capture_output=True, text=True)


def main():
    if not os.path.isfile(os.path.join(WEB, "webapp", "build.json")):
        raise SystemExit("Cloud/web missing: run build_web.py first")
    if not os.path.isdir(os.path.join(WORK, ".git")):
        os.makedirs(WORK, exist_ok=True)
        git("init", "-q")
        git("remote", "add", "origin", REPO)
    remote = git("ls-remote", "--heads", "origin", "gh-pages").stdout.strip()
    if remote:
        git("fetch", "-q", "origin", "gh-pages")
        git("checkout", "-q", "-B", "gh-pages", "FETCH_HEAD")
        git("reset", "-q", "--hard", "FETCH_HEAD")
    else:
        git("checkout", "-q", "--orphan", "gh-pages")
        git("rm", "-rfq", "--ignore-unmatch", ".")
    target = os.path.join(WORK, SLUG)
    if os.path.isdir(target):
        shutil.rmtree(target)
    shutil.copytree(WEB, target)
    with open(os.path.join(WORK, "robots.txt"), "w") as f:
        f.write("User-agent: *\nDisallow: /\n")
    with open(os.path.join(WORK, "index.html"), "w", encoding="utf-8") as f:
        f.write(HIDDEN)
    open(os.path.join(WORK, ".nojekyll"), "w").close()
    git("add", "-A")
    if git("diff", "--cached", "--quiet", check=False).returncode == 0:
        print("nothing changed:", URL)
        return
    git("commit", "-q", "-m", "Guild Tool web")
    git("push", "-q", "origin", "gh-pages")
    print("published:", URL)


if __name__ == "__main__":
    main()
