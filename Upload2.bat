rem @echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul

REM KoinHome: PC source and subfolders -> GitHub main
set "REPO=F:\github\KoinHome"
set "BRANCH=main"

where git >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Git is not installed or not in PATH.
  goto :fail
)
if not exist "%REPO%\.git" (
  echo [ERROR] Git repository not found: %REPO%
  goto :fail
)
cd /d "%REPO%" || goto :fail

for /f "delims=" %%B in ('git branch --show-current') do set "CURRENT=%%B"
if /I not "%CURRENT%"=="%BRANCH%" (
  echo [ERROR] Current branch is "%CURRENT%". Expected "%BRANCH%".
  goto :fail
)

git remote get-url origin >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Remote origin is not configured.
  goto :fail
)

REM Do not proceed while a merge or rebase is unfinished.
git rev-parse -q --verify REBASE_HEAD >nul 2>&1
if not errorlevel 1 (
  echo [ERROR] A rebase is in progress. Resolve it first.
  goto :fail
)
if exist ".git\rebase-merge" goto :operation
if exist ".git\rebase-apply" goto :operation
if exist ".git\MERGE_HEAD" goto :operation

echo.
echo [1/5] Check files, including subfolders.
git status --short
if errorlevel 1 goto :fail
echo.
echo Check that no passwords, .env files, private keys or unwanted files are included.
choice /C YN /M "Continue staging and uploading"
if errorlevel 2 goto :cancel

echo.
echo [2/5] Stage all changes recursively.
git add -A
if errorlevel 1 goto :fail

git diff --cached --quiet
if errorlevel 2 goto :fail
if errorlevel 1 (
  echo.
  echo Staged changes:
  git diff --cached --stat
  echo.
  choice /C YN /M "Commit these changes"
  if errorlevel 2 goto :cancel
  call :make_commit
  if errorlevel 1 goto :fail
) else (
  echo No local changes to commit.
)

echo.
echo [3/5] Fetch GitHub updates.
git fetch origin
if errorlevel 1 goto :fail

echo.
echo [4/5] Rebase local commits onto origin/main.
git rebase origin/%BRANCH%
if errorlevel 1 (
  echo [ERROR] Rebase stopped, possibly due to conflicts.
  echo Resolve conflicts, run git add on resolved files, then git rebase --continue.
  echo Or cancel the rebase with git rebase --abort.
  goto :fail
)

echo.
echo [5/5] Push to GitHub.
git push origin %BRANCH%
if errorlevel 1 goto :fail

echo.
echo [SUCCESS] GitHub upload completed.
git status -sb
pause
exit /b 0

:operation
echo [ERROR] A merge or rebase is already in progress. Finish it first.
:fail
echo.
echo Upload not completed. Review the messages above.
pause
exit /b 1
:cancel
echo Cancelled. No push was performed.
pause
exit /b 2

:make_commit
REM PowerShell reads Korean text and writes a UTF-8 commit message file.
set "MSGFILE=%TEMP%\koinhome_commit_%RANDOM%_%RANDOM%.txt"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$m=Read-Host 'Enter commit message in Korean or English (blank = Update KoinHome website)'; if ([string]::IsNullOrWhiteSpace($m)) {$m='Update KoinHome website'}; [System.IO.File]::WriteAllText($env:MSGFILE, $m, (New-Object System.Text.UTF8Encoding($false)))"
if errorlevel 1 exit /b 1
if not exist "%MSGFILE%" exit /b 1
git -c i18n.commitEncoding=utf-8 commit -F "%MSGFILE%"
set "RESULT=%errorlevel%"
del /q "%MSGFILE%" >nul 2>&1
exit /b %RESULT%
