LIBS = -l:libSDL3.so.0 -lXext -lXfixes -lX11 -lsystemd -lm
DATI = modello.inc punti.bin facce.bin colori.bin

umarell: umarell.s disegno.s movimento.s demo.s sessione.s attenzione.s portale.s dwell.S $(DATI)
	gcc -g "-ffile-prefix-map=$(CURDIR)=." -no-pie -o $@ umarell.s dwell.S $(LIBS)

$(DATI) &: prepara.py umarell.stl
	python3 prepara.py

.PHONY: check
check: umarell
	$(CC) tests/monitor.c dwell.S -o tests/monitor
	./tests/monitor
	python3 tests/model.py
	python3 verifica.py

anteprima.webp: umarell
	./umarell --demo | ffmpeg -loglevel error -y -f rawvideo -pix_fmt bgra -s 768x576 -framerate 24 -i - -vf scale=512:384:flags=lanczos -c:v libwebp_anim -quality 87 -loop 0 $@

portale.webp: umarell
	./umarell --portal | ffmpeg -loglevel error -y -f rawvideo -pix_fmt bgra -s 768x576 -framerate 24 -i - -vf scale=448:336:flags=lanczos -c:v libwebp_anim -quality 90 -loop 0 $@

.PHONY: deb
deb: umarell
	sh packaging/deb.sh
