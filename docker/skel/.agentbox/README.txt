Lägg ett körbart skript här som startup.sh så körs det vid varje containerstart,
t.ex. för att installera extra paket:

  #!/usr/bin/env bash
  apt-get update && apt-get install -y --no-install-recommends ffmpeg
