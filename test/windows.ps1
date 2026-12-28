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
$errors = Select-String log.txt -Pattern 'ERROR' | Select-Object -First 3
if ($errors) { $errors | ForEach-Object { "::error title=Windows app::$($_.Line)" }; exit 1 }
