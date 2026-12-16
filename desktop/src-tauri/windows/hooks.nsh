; Hooks de l'installeur NSIS (Tauri v2).
; Le nom de la règle doit rester égal à FIREWALL_RULE_NAME (src-tauri/src/system.rs) :
; l'appli s'en sert pour savoir si la règle existe.

!macro NSIS_HOOK_POSTINSTALL
  ; Une réinstallation ne doit pas empiler les règles.
  nsExec::ExecToLog 'netsh advfirewall firewall delete rule name="Télécommande Orbitale"'
  Pop $0
  nsExec::ExecToLog 'netsh advfirewall firewall add rule name="Télécommande Orbitale" dir=in action=allow protocol=TCP localport=47800-47810 profile=private program="$INSTDIR\telecommande-orbitale.exe"'
  Pop $0
  ${If} $0 != 0
    DetailPrint "Règle de pare-feu non créée (code $0) : l'appli expliquera comment l'ajouter."
  ${EndIf}
!macroend

!macro NSIS_HOOK_PREUNINSTALL
  nsExec::ExecToLog 'netsh advfirewall firewall delete rule name="Télécommande Orbitale"'
  Pop $0
!macroend
