' Silent elevated launcher: Restore Clash Verge updates
Option Explicit
On Error Resume Next

Dim sh, fso, app, dir, ps1, targetUser, targetAppData, args
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
Set app = CreateObject("Shell.Application")

dir = fso.GetParentFolderName(WScript.ScriptFullName)
ps1 = dir & "\scripts\ClashVergeUpdateBlocker.ps1"
targetUser = sh.ExpandEnvironmentStrings("%USERDOMAIN%\%USERNAME%")
targetAppData = sh.ExpandEnvironmentStrings("%APPDATA%")

args = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & ps1 & """ -Action Restore -TargetUser """ & targetUser & """ -TargetAppData """ & targetAppData & """"
app.ShellExecute "powershell.exe", args, dir, "runas", 0
