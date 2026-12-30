# Starts Gravescraper.exe in a window on a Windows machine of GitHub (.github/workflows/check.yml), waits, and takes a picture of the screen (screen.png).
# A crash or an ERROR in the log is a failure. The machine has no graphics chip, so the game draws about one picture a second.
$game = Start-Process ./Gravescraper.exe -PassThru -ArgumentList '--windowed --audio-driver Dummy --log-file log.txt -- --seed=1 "--cmd=god;spawn walker 5;spawn runner 3"'
Start-Sleep 90
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$size = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$picture = New-Object System.Drawing.Bitmap $size.Width, $size.Height
[System.Drawing.Graphics]::FromImage($picture).CopyFromScreen(0, 0, 0, 0, $picture.Size)
$picture.Save("$PWD/screen.png")
Get-Content log.txt
if ($game.HasExited) { "::error title=Windows app::The game crashed: $($game.ExitCode)"; exit 1 }
$game.Kill()
$game.WaitForExit() # or a file is still in use, and the copy fails
# What the app has prepared for the graphics chip goes into the app of the next release (scripts/shaders/plugin.gd). No failure if something is missing: the app prepares the rest.
Copy-Item "$env:APPDATA/Gravescraper/shader_cache" shaders -Recurse
"$((Get-ChildItem shaders -Recurse -File).Count) shaders are ready for the release"
$errors = Select-String log.txt -Pattern 'ERROR' | Select-Object -First 3
if ($errors) { $errors | ForEach-Object { "::error title=Windows app::$($_.Line)" }; exit 1 }

# A real crash, and then the report that a friend would send (game/report.gd): the crash is in the report, with what Windows knows, and the name of the user isn't.
$crash = Start-Process ./Gravescraper.exe -PassThru -ArgumentList '--windowed --audio-driver Dummy -- --seed=1 "--cmd=floor 2;crash"'
if (-not $crash.WaitForExit(90000)) { $crash.Kill(); "::error title=Windows app::The command crash didn't end the game"; exit 1 }
Start-Sleep 5 # Windows writes the crash down a moment later
$game = Start-Process ./Gravescraper.exe -PassThru -ArgumentList '--headless --audio-driver Dummy --log-file log2.txt -- "--cmd=wait 2;report"'
foreach ($i in 1..60) { Start-Sleep 1; $report = Get-ChildItem "$HOME/Downloads/Gravescraper report*.zip" -ErrorAction SilentlyContinue; if ($report) { break } }
Start-Sleep 2
$game.Kill()
if (-not $report) { Get-Content log2.txt; "::error title=Windows app::No report in Downloads"; exit 1 }
$page = node scripts/read_report.mjs $report[0].FullName logs
$page
foreach ($wanted in 'without a goodbye', 'the game crashed at', 'exception', 'cores') { if (-not ($page -match $wanted)) { "::error title=Windows app::The report says nothing about: $wanted"; exit 1 } }
if ($page -match [regex]::Escape($env:USERNAME) -or $page -match [regex]::Escape($env:COMPUTERNAME)) { "::error title=Windows app::The name of the user or of the computer is in the report"; exit 1 }
