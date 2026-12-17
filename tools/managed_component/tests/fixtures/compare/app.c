int api(void)
{
    return 1;
}
int main(void)
{
    return api();
}

#ifdef EXTRA_API
int extra_api(void)
{
    return 2;
}
int extra_data = 3;
_Thread_local int extra_tls = 4;
__attribute__((weak)) int optional_hook(void)
{
    return 1;
}
__asm__(".globl layout_label\nlayout_label:\n");
#endif
