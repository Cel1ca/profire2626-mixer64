# Sveglia la ProFire 2626: la seleziona e fa un cambio di frequenza 88.2 -> 44.1 kHz
NOME="ProFire 2626 Multichannel"
SAS="/usr/local/bin/SwitchAudioSource"
FIX="/usr/local/bin/profire_fix"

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

# 2. Attesa per Element
sleep 10

# 3. Seleziona la ProFire come output
"$SAS" -t output -s "$NOME" || exit 1

# 4. La scossa: 88200, pausa di 2 secondi, 44100
"$FIX" || exit 1
sleep 1

# 5. Conferma l'output
"$SAS" -t output -s "$NOME"
