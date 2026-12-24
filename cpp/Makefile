CXX ?= g++
CXXFLAGS ?= -std=c++17 -O2 -Wall -Wextra

all: svp-tool

svp-tool: main.cpp
	$(CXX) $(CXXFLAGS) -o $@ main.cpp

clean:
	rm -f svp-tool

.PHONY: all clean
