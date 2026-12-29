' Starts win-run-throne.ps1 without a console window.
' Task Scheduler should run this file with wscript.exe (see win-run-throne.ps1).
' powershell.exe -WindowStyle Hidden still creates a console window for a moment;
' wscript.exe is a GUI-subsystem host, so nothing flashes.

Set fso = CreateObject("Scripting.FileSystemObject")
script = fso.BuildPath(fso.GetParentFolderName(WScript.ScriptFullName), "win-run-throne.ps1")

cmd = "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File " & Chr(34) & script & Chr(34)

Set shell = CreateObject("WScript.Shell")
code = shell.Run(cmd, 0, True)
WScript.Quit code
