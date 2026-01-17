#include <nds.h>
#include <stdio.h>

int main(void) {
    consoleDemoInit();
    printf("Initializing Python...\n");
    printf("Hello World from C Launcher\n");
    while(1) {
        swiWaitForVBlank();
    }
}
