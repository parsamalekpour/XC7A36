// Independent executable arithmetic/raster model, not HDL simulation.
// Build: g++ -O2 -std=c++11 validate_model.cpp -o validate_model
#include <cassert>
#include <cstdint>
#include <cstdio>
unsigned crc_right(unsigned c,unsigned w) {
    for(int b=0;b<10;++b)
        c=(c>>1)^(((c^(w>>b))&1)?0x23000:0);
    return c;
}
unsigned crc_left(unsigned c,unsigned w) {
    for(int b=0;b<10;++b) {
        unsigned fb=((c>>17)^(w>>b))&1;
        c=((c<<1)&0x3ffff)^(fb?0x31:0);
    }
    return c;
}
unsigned rev18(unsigned c) {
    unsigned r=0;
    for(int b=0;b<18;++b) r=(r<<1)|((c>>b)&1);
    return r;
}
unsigned pack9(unsigned v) {
    v &= 511;
    return v | ((!(v&256))<<9);
}
unsigned anc8(unsigned v) {
    unsigned p=0;
    for(int i=0;i<8;i++) p^=(v>>i)&1;
    return pack9(v|(p<<8));
}
unsigned xyz(bool v,bool h) {
    return 512|(v<<7)|(h<<6)|((v^h)<<5)|(h<<4)|(v<<3)|((v^h)<<2);
}
int main() {
    unsigned actual_anc[]={0,1023,1023,0x241,0x101,0x104,0x284,0x24b,0x200,0x101,0x216};
    unsigned bytes[]={0x41,0x01,0x04,0x84,0x4b,0x00,0x01};
    unsigned sum=0;
    for(int i=0;i<7;++i) {
        assert(actual_anc[i+3]==anc8(bytes[i]));
        sum+=actual_anc[i+3]&511;
    }
    assert(actual_anc[10]==pack9(sum));
    unsigned crc[2]={0,0},ref[2]={0,0};
    for(int i=0;i<1280;++i)
        for(int ch=0;ch<2;ch++) {
            crc[ch]=crc_right(crc[ch],ch?64:512);
            ref[ch]=crc_left(ref[ch],ch?64:512);
        }
    assert(crc[0]==0xe2b1 && crc[1]==0x9056);
    unsigned htx=0,hrx=0,ztx=0,zrx=0;
    unsigned bars[]={64,189,314,439,565,690,815,940};
    unsigned active=0,anc_count=0,crc_count=0;
    for(unsigned n=0;n<3300*750+16;++n) {
        unsigned x=n%3300,l=(n/3300)%750+1,ch=x&1;
        bool v=l<=25 || l>=746;
        unsigned d=ch?64:512,expected=d;
        if(x<8 || (x>=732 && x<740)) {
            unsigned k=(x<8?x:x-732)/2;
            d=k==0?1023:k==3?xyz(v,x<8):0;
            const unsigned trs[2][2]={{0x200,0x274},{0x2ac,0x2d8}};
            expected=k==0?1023:k==3?trs[v][x<8]:0;
        } else if(x<12) {
            d=x<10?((~(l>>6)&1)<<9)|((l&127)<<2):512|((l>>7)<<2);
            expected=x<10?((l&64?0:512)+(l%128)*4):512+(l/128)*4;
        } else if(x<16) {
            unsigned shift=x<14?0:9;
            d=pack9(crc[ch]>>shift);
            expected=pack9(rev18(ref[ch])>>shift);
            ++crc_count;
        } else if(l==10 && x>=17 && x<=37 && ch) {
            d=expected=actual_anc[(x-17)/2];
            ++anc_count;
        } else if(x>=740 && !v && ch) {
            unsigned b=0;
            for(unsigned boundary=1060;boundary<=2980;boundary+=320) if(x>=boundary) ++b;
            d=bars[b];
            expected=64+((x-740)/320*876+3)/7;
        }
        assert(d==expected);
        if(n<3300*750 && !v && x>=740) ++active;
        if(x>=740 || x<12) {
            if(x==740 || x==741) crc[ch]=ref[ch]=0;
            crc[ch]=crc_right(crc[ch],d);
            ref[ch]=crc_left(ref[ch],expected);
            assert(crc[ch]==rev18(ref[ch]));
        }
        unsigned out=0,dec=0;
        for(int b=0;b<10;b++) {
            unsigned s=((d>>b)^(htx>>4)^(htx>>8))&1;
            htx=((htx<<1)|s)&511;
            ztx^=s;
            out|=ztx<<b;
        }
        // Repeat the working project's exact 5-lane DDR lane ordering.
        unsigned low=out&31, high=out>>5;
        unsigned wire_word=low|(high<<5);
        for(int b=0;b<10;b++) {
            unsigned bit=(wire_word>>b)&1,s=bit^zrx;
            dec|=((s^(hrx>>4)^(hrx>>8))&1)<<b;
            hrx=((hrx<<1)|s)&511; zrx=bit;
        }
        assert(dec==d);
    }
    assert(active==720*2560 && anc_count==11 && crc_count==751*4);
    std::printf("PASS: %u words, %u active words, %u VPID words, %u CRC words\n",
                3300*750+16,active,anc_count,crc_count);
}
