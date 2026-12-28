set -euo pipefail
git init -q -b main
git config user.name "Marta Wolff"
git config user.email "mwolff@payout.test"
export GIT_AUTHOR_DATE="2024-11-04T10:00:00Z" GIT_COMMITTER_DATE="2024-11-04T10:00:00Z"
git add worker
git commit --trailer agent-session-id:d2352f16-26f2-40b1-8f82-6221f821d900 -qm "Add payout worker retry (#31)"
sed 's/MAX_ATTEMPTS = 3/MAX_ATTEMPTS = 7/' worker/retry.py > worker/retry.py.new
mv worker/retry.py.new worker/retry.py
export GIT_AUTHOR_DATE="2025-03-14T16:20:00Z" GIT_COMMITTER_DATE="2025-03-14T16:20:00Z"
git add worker
git commit --trailer agent-session-id:d2352f16-26f2-40b1-8f82-6221f821d900 -qm "PAY-311: raise payout attempts from 3 to 7 (#58)"
