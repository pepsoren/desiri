export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt PYTHONDONTWRITEBYTECODE=1
export PATH="$PATH:/nix/store/rr1fzxzzv5pnz5wm6yfcxinnwid64x71-ffmpeg-8.1.2-bin/bin"
PY=~/projects/moba-art/audio/clap/.venv/bin/python
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-2} OPENBLAS_NUM_THREADS=${OPENBLAS_NUM_THREADS:-2}
