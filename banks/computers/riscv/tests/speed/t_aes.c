#include "tiny-AES-c/aes.h"
int main(){static struct AES_ctx c;static uint8_t k[16],iv[16],b[1024];AES_init_ctx_iv(&c,k,iv);AES_CTR_xcrypt_buffer(&c,b,1024);return b[0]|1;}
