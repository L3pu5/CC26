all: build clean

build:
	@as ./main.s -o main.o
	@ld main.o
	./a.out

clean:
	@rm main.o