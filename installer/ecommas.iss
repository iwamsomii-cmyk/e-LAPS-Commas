; Setup ya Windows ya e-LAPS Commas (Inno Setup).
; AppId lazima libaki lilelile daima - ndiyo inayofanya setup mpya "isasishe" ya zamani.
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{8E3B6F2A-4C1D-4F7E-9A52-3D6C1B7E0A11}
AppName=e-LAPS Commas
AppVersion={#AppVersion}
AppPublisher=e-LAPS
DefaultDirName={autopf}\e-LAPS Commas
DefaultGroupName=e-LAPS Commas
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=e-LAPS-Commas-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Weka njia ya mkato kwenye Desktop"; GroupDescription: "Njia za mkato:"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\e-LAPS Commas"; Filename: "{app}\ecommas.exe"
Name: "{autodesktop}\e-LAPS Commas"; Filename: "{app}\ecommas.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\ecommas.exe"; Description: "Fungua e-LAPS Commas"; Flags: nowait postinstall skipifsilent
