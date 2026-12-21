// Independent full-frame arithmetic model. This checks the actual
// scrambler mask constants extracted from sdi_scrambler20.v.
// Run in this directory: g++ -O2 -std=c++11 validate_model.cpp -o check && ./check
#include <cassert>
#include <cstdio>
#include <fstream>
#include <string>
#include <regex>
#include <cstdint>
unsigned crc_r(unsigned c,unsigned w) {
    for(int b=0;b<10;b++) c=(c>>1)^(((c^(w>>b))&1)?0x23000:0);
    return c;
}
unsigned crc_l(unsigned c,unsigned w) {
    for(int b=0;b<10;b++) {
        unsigned fb=((c>>17)^(w>>b))&1;
        c=((c<<1)&0x3ffff)^(fb?0x31:0);
    }
    return c;
}
unsigned rev18(unsigned c) {
    unsigned r=0;
    for(int j=0;j<18;j++) r=(r<<1)|((c>>j)&1);
    return r;
}
unsigned pack9(unsigned v) {
    v&=511;
    return v|((!(v&256))<<9);
}
unsigned anc8(unsigned v) { return pack9(v|(__builtin_parity(v)<<8)); }
int main() {
    unsigned hm[9]={},zm[20]={};
    bool hs[9]={},zs[20]={};
    std::ifstream fs("sdi_scrambler20.v");
    assert(fs.good());
    std::regex expr("(history_next|next_encoded)\\[([0-9]+)\\].*29'h([0-9a-fA-F]+)");
    std::string ln;
    while(std::getline(fs,ln)) {
        std::smatch m;
        if(!std::regex_search(ln,m,expr)) continue;
        unsigned i=std::stoul(m[2]),mask=std::stoul(m[3],nullptr,16);
        if(m[1]=="history_next"){assert(i<9);hm[i]=mask;hs[i]=true;}
        else {assert(i<20);zm[i]=mask;zs[i]=true;}
    }
    for(bool b:hs) assert(b);
    for(bool b:zs) assert(b);
    const unsigned pkt[]={0,1023,1023,0x241,0x101,0x104,0x189,0x1cb,0x180,0x101,0x21b};
    const unsigned bytes[]={0x41,0x01,0x04,0x89,0xcb,0x80,0x01};
    unsigned sum=0;
    for(unsigned i=0;i<7;i++) {
        assert(pkt[i+3]==anc8(bytes[i]));
        sum+=pkt[i+3]&511;
    }
    assert(pkt[10]==pack9(sum));
    unsigned cr[2]={},cl[2]={};
    for(unsigned i=0;i<1920;i++)
        for(unsigned ch=0;ch<2;ch++) {
            cr[ch]=crc_r(cr[ch],ch?64:512);
            cl[ch]=crc_l(cl[ch],ch?64:512);
        }
    assert(cr[0]==0x2a7f6 && cr[1]==0x37cfe);
    unsigned h=0,z=0,decode_h=0,decode_z=0,active=0,anc_count=0,crc_pairs=0;
    unsigned serial_h=0,serial_z=0;
    const unsigned bars[]={64,189,314,439,565,690,815,940};
    for(unsigned n=0;n<2200*1125+8;n++) {
        unsigned x=n%2200,l=(n/2200)%1125+1;
        bool v=(l<42 || l>1121);
        unsigned w[2]={512,64},ref[2]={512,64};
        if(x==0 || x==276) w[0]=w[1]=ref[0]=ref[1]=1023;
        else if(x==1 || x==2 || x==277 || x==278) w[0]=w[1]=ref[0]=ref[1]=0;
        else if(x==3 || x==279) {
            bool e=x==3;
            unsigned xyz=512|(v<<7)|(e<<6)|((v^e)<<5)|(e<<4)|(v<<3)|((v^e)<<2);
            w[0]=w[1]=xyz;
            ref[0]=ref[1]=e?(v?0x2d8:0x274):(v?0x2ac:0x200);
        } else if(x==4) {
            w[0]=w[1]=((~(l>>6)&1)<<9)|((l&127)<<2);
            ref[0]=ref[1]=(l&64?0:512)+(l%128)*4;
        } else if(x==5) {
            w[0]=w[1]=512|((l>>7)<<2);
            ref[0]=ref[1]=512+(l/128)*4;
        } else if(x==6 || x==7) {
            ++crc_pairs;
            for(unsigned ch=0;ch<2;ch++) {
                w[ch]=pack9(cr[ch]>>(x==7?9:0));
                ref[ch]=pack9(rev18(cl[ch])>>(x==7?9:0));
            }
        } else if(l==10 && x>=8 && x<=18) {
            w[0]=w[1]=ref[0]=ref[1]=pkt[x-8]; anc_count+=2;
        } else if(x>=280 && !v) {
            unsigned b=0;
            for(unsigned edge=520;edge<=1960;edge+=240) if(x>=edge) ++b;
            w[1]=bars[b];ref[1]=64+((x-280)/240*876+3)/7;
        }
        assert(w[0]==ref[0] && w[1]==ref[1]);
        if(x>=280 && !v && n<2200*1125) ++active;
        if(x>=280 || x<6)
            for(unsigned ch=0;ch<2;ch++) {
                if(x==280) cr[ch]=cl[ch]=0;
                cr[ch]=crc_r(cr[ch],w[ch]);
                cl[ch]=crc_l(cl[ch],ref[ch]);
                assert(cr[ch]==rev18(cl[ch]));
            }
        unsigned raw=w[0]|(w[1]<<10),packed=(h<<20)|raw,nh=0,enc=0;
        for(unsigned b=0;b<9;b++) nh|=__builtin_parity(packed&hm[b])<<b;
        for(unsigned b=0;b<20;b++) enc|=(z^__builtin_parity(packed&zm[b]))<<b;
        // Compare actual mask logic to serial recurrence across all pairs.
        unsigned serial_enc=0;
        for(unsigned b=0;b<20;b++) {
            unsigned s=((raw>>b)^(serial_h>>4)^(serial_h>>8))&1;
            serial_h=((serial_h<<1)|s)&511;
            serial_z^=s;
            serial_enc|=serial_z<<b;
        }
        assert(enc==serial_enc && nh==serial_h);
        h=nh; z=enc>>19;
        // Model the four sequential five-bit OSERDES groups (D1..D4).
        unsigned recovered=0;
        for(unsigned group=0;group<4;group++)
            for(unsigned lane=0;lane<5;lane++)
                recovered|=((enc>>(5*group+lane))&1)<<(5*group+lane);
        unsigned decoded=0;
        for(unsigned b=0;b<20;b++) {
            unsigned bit=(recovered>>b)&1,s=bit^decode_z;
            decoded|=((s^(decode_h>>4)^(decode_h>>8))&1)<<b;
            decode_h=((decode_h<<1)|s)&511;decode_z=bit;
        }
        assert(decoded==raw);
    }
    assert(active==1920*1080 && anc_count==22 && crc_pairs==2*1126);
    printf("PASS: %d pairs, %d active pixels, %d VPID words, %d CRC pairs; actual RTL XOR masks match serial reference\n",
           2200*1125+8,active,anc_count,crc_pairs);
}
