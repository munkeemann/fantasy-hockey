; Frostbreak-Setup.exe: the one file a friend downloads (#350, the owner: "I want this to be as friendly as possible to
; non-technical people"). Inno Setup 6.7, which GitHub's Windows machines have. tools/installer/build_installer.py runs it:
;   ISCC /DBuild=<N> /DGame=<the folder build_win.py made> /O<out> frostbreak.iss
;
; For one person, without an administrator password, into %LOCALAPPDATA%\Programs\Frostbreak: a folder of theirs, so
; the in-game updater can replace the game's files. Two presses: Install, then Finish (which starts the game). The same
; folder every time, over whatever is there:
; - the files are all replaced and what an update left behind is deleted, so the folder is always one build;
; - never an older build over a newer one: the in-game updater may have moved on since this installer was downloaded,
;   and people open the installer again to play. build.txt, in every build's zip, says which build is there;
; - while the game is open nothing is touched: it asks to close it first.
; Settings, match logs and the tournament live elsewhere (%APPDATA%\Godot\app_userdata\Frostbreak) and are never touched.
; side.bmp and small.bmp: assets/icon/icon_256.png on the game's night blue.

#ifndef Build
  #error Pass /DBuild=<build number>
#endif
#ifndef Game
  #error Pass /DGame=<folder of the exported game>
#endif

[Setup]
; (AppId also names the uninstall entry in Code below: never change it, or a second Frostbreak shows up in Windows' list)
AppId={{3BD1160E-3F66-4D12-BA73-0A44E3C7629C}
AppName=Frostbreak
AppVersion={#Build}
AppVerName=Frostbreak
AppPublisherURL=https://munkeemann.github.io/fantasy-hockey/play/
VersionInfoVersion=0.0.0.{#Build}
VersionInfoDescription=Frostbreak installer
VersionInfoProductName=Frostbreak
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\Frostbreak
UsePreviousAppDir=no
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=no
; (our own words for a game that is still open: GameOpen below)
CloseApplications=no
RestartApplications=no
; (a few seconds of copying: stopped half way, a game that was there before would be missing files)
AllowCancelDuringInstall=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputBaseFilename=Frostbreak-Setup
SetupIconFile=..\..\assets\icon\icon.ico
WizardStyle=modern
WizardImageFile=side.bmp
WizardSmallImageFile=small.bmp
UninstallDisplayName=Frostbreak
UninstallDisplayIcon={app}\Frostbreak.exe
Compression=lzma2/max
SolidCompression=yes
LZMAUseSeparateProcess=yes

[Messages]
SetupAppTitle=Frostbreak
SetupWindowTitle=Frostbreak
UninstallAppTitle=Remove Frostbreak
UninstallAppFullTitle=Remove Frostbreak
WizardReady=Install Frostbreak
ReadyLabel1=3v3 fantasy hockey, for this PC.
ReadyLabel2a=Press Install. It goes in a folder of your own and needs no administrator password.%n%nYou get a Frostbreak icon on your desktop and in the Start menu.
ReadyLabel2b=Press Install. It goes in a folder of your own and needs no administrator password.%n%nYou get a Frostbreak icon on your desktop and in the Start menu.
FinishedHeadingLabel=Frostbreak is ready
FinishedLabelNoIcons=Next time, start it with the Frostbreak icon on your desktop or in the Start menu. You don't need this installer again: the game looks for newer versions by itself.
FinishedLabel=Next time, start it with the Frostbreak icon on your desktop or in the Start menu. You don't need this installer again: the game looks for newer versions by itself.
ClickFinish=Press Finish. With Play Frostbreak ticked, the game starts.
ConfirmUninstall=Remove Frostbreak from this PC?%n%nYour settings and match logs are kept. A message says where.
UninstalledAll=Frostbreak is removed.

[InstallDelete]
; What another build or the in-game updater may have left: gone before this build's files go in.
Type: files; Name: "{app}\build.txt"
Type: files; Name: "{app}\*.old"
Type: files; Name: "{app}\*.dll"
Type: filesandordirs; Name: "{app}\.frostbreak-update"

[Files]
Source: "{#Game}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autodesktop}\Frostbreak"; Filename: "{app}\Frostbreak.exe"; WorkingDir: "{app}"
Name: "{autoprograms}\Frostbreak"; Filename: "{app}\Frostbreak.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\Frostbreak.exe"; Description: "Play Frostbreak"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; (files the in-game updater put there aren't in the installer's own list)
Type: files; Name: "{app}\Frostbreak.exe"
Type: files; Name: "{app}\README.txt"
Type: files; Name: "{app}\build.txt"
Type: files; Name: "{app}\*.old"
Type: files; Name: "{app}\*.dll"
Type: filesandordirs; Name: "{app}\.frostbreak-update"
Type: dirifempty; Name: "{app}"

[Code]
const
  ReadWriteAlone = $12;   { open for reading and writing, shared with nobody: fails on a program that is running }

{ The build in the folder already: build.txt's number, 0 when there is none (or no game). }
function InstalledBuild(const Dir: String): Integer;
var
  Text: AnsiString;
begin
  Result := 0;
  if FileExists(Dir + 'Frostbreak.exe') then
    if LoadStringFromFile(Dir + 'build.txt', Text) then
      Result := StrToIntDef(Trim(String(Text)), 0);
end;

function InUse(const Name: String): Boolean;
var
  F: TFileStream;
begin
  Result := False;
  if FileExists(Name) then
  begin
    try
      F := TFileStream.Create(Name, ReadWriteAlone);
      F.Free;
    except
      Result := True;
    end;
  end;
end;

{ Tries for 3 seconds: a game that was just closed, or an antivirus looking at a file, lets go by itself. }
function GameOpen(const Dir: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to 10 do
  begin
    Result := InUse(Dir + 'Frostbreak.exe') or InUse(Dir + 'Frostbreak.exe.old') or
      InUse(Dir + 'steady_locale.dll') or InUse(Dir + 'steady_locale.dll.old');
    if not Result then
      Exit;
    Sleep(300);
  end;
end;

{ True once the game is closed, False when the person gives up (or nobody is there to ask: a silent run). }
function GameClosed(const Dir: String): Boolean;
begin
  Result := True;
  while GameOpen(Dir) do
    if SuppressibleMsgBox('Frostbreak is still open.' + #13#10 + #13#10 + 'Close the game, then press Retry.',
      mbInformation, MB_RETRYCANCEL, IDCANCEL) <> IDRETRY then
    begin
      Result := False;
      Exit;
    end;
end;

function InitializeSetup(): Boolean;
var
  Dir: String;
  Have, Code: Integer;
begin
  Result := True;
  Dir := ExpandConstant('{localappdata}\Programs\Frostbreak\');
  Have := InstalledBuild(Dir);
  if Have > {#Build} then
  begin
    Log(Format('Build %d is installed, newer than this installer (%d): nothing to do', [Have, {#Build}]));
    Result := False;
    if SuppressibleMsgBox('You already have Frostbreak, in a newer version than this installer.' + #13#10 + #13#10 +
      'You can delete the installer and start the game with the Frostbreak icon on your desktop or in the Start menu.' + #13#10 + #13#10 +
      'Play now?', mbInformation, MB_YESNO, IDNO) = IDYES then
      Exec(Dir + 'Frostbreak.exe', '', Dir, SW_SHOWNORMAL, ewNoWait, Code);
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if not GameClosed(ExpandConstant('{app}\')) then
    Result := 'Frostbreak is still open, so nothing was changed. Close the game, then open this installer again.';
end;

{ Windows' list of apps would go on showing this build's number after the game has updated itself: no number there. }
procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    RegDeleteValue(HKEY_CURRENT_USER,
      'Software\Microsoft\Windows\CurrentVersion\Uninstall\{3BD1160E-3F66-4D12-BA73-0A44E3C7629C}_is1', 'DisplayVersion');
end;

function InitializeUninstall(): Boolean;
begin
  Result := GameClosed(ExpandConstant('{app}\'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Mine: String;
begin
  Mine := ExpandConstant('{userappdata}\Godot\app_userdata\Frostbreak');
  if (CurUninstallStep = usPostUninstall) and (not UninstallSilent()) and DirExists(Mine) then
    MsgBox('Your settings and match logs are still on this PC, in case you come back:' + #13#10 + #13#10 + Mine + #13#10 + #13#10 +
      'Delete that folder if you don''t want them.', mbInformation, MB_OK);
end;
