#include "QR-Code-generator/c/qrcodegen.h"
int main(){static uint8_t q[qrcodegen_BUFFER_LEN_FOR_VERSION(4)],t[qrcodegen_BUFFER_LEN_FOR_VERSION(4)];
return qrcodegen_encodeText("https://github.com/robbbates/VMH11",t,q,qrcodegen_Ecc_LOW,1,4,
#ifdef ONE
 qrcodegen_Mask_0
#else
 qrcodegen_Mask_AUTO
#endif
 ,0)?qrcodegen_getSize(q):0;}
