import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta

PR = "... on PullRequest { number title url isDraft updatedAt repository { nameWithOwner } reviewDecision commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } }"
ISSUE = "... on Issue { number title url updatedAt repository { nameWithOwner } comments { totalCount } }"
QUERY = f"""{{
  viewer {{
    login name avatarUrl
    contributionsCollection {{ contributionCalendar {{ totalContributions weeks {{ contributionDays {{ date contributionCount contributionLevel }} }} }} }}
    repositories(first: 8, ownerAffiliations: [OWNER, COLLABORATOR, ORGANIZATION_MEMBER], orderBy: {{field: PUSHED_AT, direction: DESC}}) {{
      nodes {{ nameWithOwner url stargazerCount pushedAt isPrivate primaryLanguage {{ name color }}
        issues(states: OPEN) {{ totalCount }} pullRequests(states: OPEN) {{ totalCount }}
        defaultBranchRef {{ target {{ ... on Commit {{ statusCheckRollup {{ state }} }} }} }} }}
    }}
    pullRequests(states: OPEN, first: 10, orderBy: {{field: UPDATED_AT, direction: DESC}}) {{ nodes {{ {PR} }} }}
  }}
  reviews: search(type: ISSUE, query: "is:pr is:open review-requested:@me archived:false", first: 10) {{ nodes {{ {PR} }} }}
  issues: search(type: ISSUE, query: "is:issue is:open assignee:@me archived:false sort:updated-desc", first: 10) {{ nodes {{ {ISSUE} }} }}
}}"""


def gh(*args):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, timeout=40)
    if r.returncode:
        raise RuntimeError(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "gh falhou")
    return json.loads(r.stdout) if r.stdout.strip() else None


def html_url(api_url, repo):
    if not api_url:
        return f"https://github.com/{repo}"
    path = api_url.replace("https://api.github.com/repos/", "https://github.com/")
    return path.replace("/pulls/", "/pull/").replace("/commits/", "/commit/")


def notifications():
    out = []
    for n in gh("api", "notifications?per_page=30") or []:
        repo = n["repository"]["full_name"]
        out.append({
            "id": n["id"],
            "unread": n["unread"],
            "reason": n["reason"],
            "type": n["subject"]["type"],
            "title": n["subject"]["title"],
            "repo": repo,
            "url": html_url(n["subject"].get("url"), repo),
            "time": n["updated_at"],
        })
    return out


def streak(days):
    counts = {d["date"]: d["contributionCount"] for d in days}
    day = date.today()
    if not counts.get(day.isoformat()):
        day -= timedelta(days=1)
    n = 0
    while counts.get(day.isoformat()):
        n += 1
        day -= timedelta(days=1)
    return n


def pr(n):
    if not n.get("url"):
        return None
    commits = (n.get("commits") or {}).get("nodes") or [{}]
    return {
        "repo": n["repository"]["nameWithOwner"],
        "number": n["number"],
        "title": n["title"],
        "url": n["url"],
        "draft": n.get("isDraft", False),
        "decision": n.get("reviewDecision") or "",
        "checks": ((commits[0].get("commit") or {}).get("statusCheckRollup") or {}).get("state", ""),
        "time": n["updatedAt"],
    }


def runs(repo):
    data = gh("api", f"repos/{repo}/actions/runs?per_page=3") or {}
    return [{
        "id": r["id"],
        "repo": repo,
        "name": r["name"],
        "title": r["display_title"],
        "branch": r["head_branch"],
        "status": r["status"],
        "conclusion": r["conclusion"] or "",
        "url": r["html_url"],
        "time": r["created_at"],
    } for r in data.get("workflow_runs", [])]


def full():
    data = gh("api", "graphql", "-f", f"query={QUERY}")["data"]
    v = data["viewer"]
    cal = v["contributionsCollection"]["contributionCalendar"]
    days = [d for w in cal["weeks"] for d in w["contributionDays"]]
    repos = [{
        "name": r["nameWithOwner"],
        "url": r["url"],
        "stars": r["stargazerCount"],
        "private": r["isPrivate"],
        "language": (r["primaryLanguage"] or {}).get("name", ""),
        "color": (r["primaryLanguage"] or {}).get("color") or "",
        "issues": r["issues"]["totalCount"],
        "prs": r["pullRequests"]["totalCount"],
        "checks": (((r.get("defaultBranchRef") or {}).get("target") or {}).get("statusCheckRollup") or {}).get("state", ""),
        "time": r["pushedAt"],
    } for r in v["repositories"]["nodes"]]
    with ThreadPoolExecutor(6) as pool:
        recent = [run for batch in pool.map(lambda r: runs(r["name"]), repos) for run in batch]
    return {
        "user": {"login": v["login"], "name": v["name"] or v["login"], "avatar": v["avatarUrl"]},
        "total": cal["totalContributions"],
        "streak": streak(days),
        "weeks": [[{"date": d["date"], "count": d["contributionCount"], "level": d["contributionLevel"]} for d in w["contributionDays"]] for w in cal["weeks"][-26:]],
        "repos": repos,
        "runs": sorted(recent, key=lambda r: r["time"], reverse=True)[:10],
        "prs": [p for p in map(pr, v["pullRequests"]["nodes"]) if p],
        "reviews": [p for p in map(pr, data["reviews"]["nodes"]) if p],
        "issues": [{
            "repo": i["repository"]["nameWithOwner"],
            "number": i["number"],
            "title": i["title"],
            "url": i["url"],
            "comments": i["comments"]["totalCount"],
            "time": i["updatedAt"],
        } for i in data["issues"]["nodes"] if i.get("url")],
    }


if __name__ == "__main__":
    try:
        out = {"notifications": notifications()} if sys.argv[1:] == ["notifications"] else full()
    except FileNotFoundError:
        out = {"error": "missing"}
    except Exception as e:
        out = {"error": str(e)[:200]}
    print(json.dumps(out, ensure_ascii=False))
