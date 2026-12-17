# Sveglia la ProFire 2626: la seleziona e fa un cambio di frequenza 88.2 -> 44.1 kHz
NOME="ProFire 2626 Multichannel"
SAS="/usr/local/bin/SwitchAudioSource"
FIX="/usr/local/bin/profire_fix"

# Diagnosi: salva lo stato della scheda (sola lettura, massimo 5 secondi, non blocca mai la sveglia)
DIAG="$HOME/Library/Application Support/ProFireMixer"
STAMP=$(date +%Y%m%d-%H%M%S)
foto() {
  { date; sysctl -n kern.boottime; "$SAS" -c -t output
    /usr/sbin/ioreg -r -c m_audio_D_FWDICEEngine -d1 -l -w0 | grep -E 'IOAudioEngineState|IOAudioSampleRate"|NumActiveUserClients'
    /usr/bin/perl -e 'alarm 5; exec { $ARGV[0] } @ARGV' "$DIAG/pfread"
  } > "$DIAG/snapshots/$STAMP-$1.txt" 2>&1 || true
}

# 1. Aspetta che la scheda compaia (massimo 60 secondi)
trovata=0
for i in {1..60}; do
  if "$SAS" -a -t output | grep -qxF "$NOME"; then trovata=1; break; fi
  sleep 1
done
if [ $trovata -eq 0 ]; then
  echo "ProFire 2626 non trovata: controlla che sia accesa e collegata." >&2
  exit 1
fi

foto 1-trovata

# 2. Attesa per Element
sleep 10
foto 2-prima-della-scossa

# 3. Seleziona la ProFire come output
"$SAS" -t output -s "$NOME" || exit 1

# 4. La scossa: 88200, pausa di 2 secondi, 44100
frequenza() {
  /usr/sbin/ioreg -r -c m_audio_D_FWDICEEngine -d1 -l -w0 | grep -oE 'SampleRateWholeNumber"=[0-9]+' | head -1 | cut -d= -f2
}
for tentativo in 1 2 3; do
  "$FIX" || exit 1
  sleep 4   # il ritorno a 44100 richiede tempo: non leggere la scheda prima
  [ "$(frequenza)" = "44100" ] && break
done
foto 3-dopo-la-scossa

# 5. Conferma l'output
"$SAS" -t output -s "$NOME"
