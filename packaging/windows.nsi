Unicode true
Name "Nomad Life Simulator 0.59 Preview"
OutFile "../build/nomad-setup.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\NomadLifePreview"
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles
Section
  SetOutPath "$INSTDIR"
  File "../build/nomad.exe"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Nomad Life Preview.lnk" "$INSTDIR\nomad.exe"
SectionEnd
Section "Uninstall"
  Delete "$SMPROGRAMS\Nomad Life Preview.lnk"
  Delete "$INSTDIR\nomad.exe"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
