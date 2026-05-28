#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LOG_FILE "/tmp/python_ver.log"

int main() {
    FILE *log_fp;
    FILE *pipe;
    char version_buf[128];

    int ret = system("which python3.9 > /dev/null 2>&1");
    if (ret != 0) {
        printf("Error: Python 3.9 not found\n");
        log_fp = fopen(LOG_FILE, "w");
        if (log_fp) {
            fprintf(log_fp, "Error: Python 3.9 not found\n");
            fclose(log_fp);
        }
        return 1;
    }

    pipe = popen("python3.9 --version 2>&1", "r");
    if (!pipe) return 1;

    memset(version_buf, 0, sizeof(version_buf));
    fgets(version_buf, sizeof(version_buf), pipe);
    pclose(pipe);

    version_buf[strcspn(version_buf, "\n")] = '\0';

    printf("Detected Python Version: %s\n", version_buf);

    log_fp = fopen(LOG_FILE, "w");
    if (log_fp) {
        fprintf(log_fp, "Detected Python Version: %s\n", version_buf);
        fclose(log_fp);
    }

    return 0;
}
