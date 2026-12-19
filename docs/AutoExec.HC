// GRAND THEFT AUTOEXEC VI  |  Chore Chase  /  endless edition
// Standalone HolyC game. Load with #include "AutoExec.HC";
// Arrow keys or A/D change lanes. Space starts a run or retries.
// P pauses, M mutes, Esc returns to the prompt.
// Lighting reference: T:/Demo/Graphics/Shading.HC by Terry A. Davis.
// All geometry, game logic, lettering and sound are in this file.

CDC *vaDC;
I32 vaBuf[12];
I64 vaKey=0,vaScan=0,vaMode=0,vaAim,vaDisks,vaDents,vaRow;
I64 vaFlash,vaMute=0,vaSound=-1,vaCombo,vaBonus,vaScore,vaBest=0,vaPB;
I64 vaSeed,vaRuns=0,vaKind,vaSave,vaTurn,vaSky=0;
F64 vaBend,vaSweep;
F64 vaLast,vaX,vaDist,vaClock=0.0,vaFx,vaHit,vaSpeed;
F64 vaLX,vaLY,vaLZ;

U0 VLine(I64 c,I64 x,I64 y,I64 u,I64 v)
{
  vaDC->color=c;
  GrLine(vaDC,x,y,u,v);
}

U0 VRect(I64 c,I64 x,I64 y,I64 w,I64 h)
{
  if (w>0 && h>0) {
    vaDC->color=c;
    GrRect(vaDC,x,y,w,h);
  }
}

U0 VText(I64 c,I64 x,I64 y,U8 *s)
{
  vaDC->color=c;
  GrPrint(vaDC,x,y,"%s",s);
}

U0 VCenter(I64 c,I64 y,U8 *s)
{
  VText(c,320-4*StrLen(s),y,s);
}

U0 VQuad(I64 c,I64 x,I64 y,I64 a,I64 b,I64 d,I64 e,I64 f,I64 h)
{
  vaBuf[0]=x; vaBuf[1]=y; vaBuf[3]=a; vaBuf[4]=b;
  vaBuf[6]=d; vaBuf[7]=e; vaBuf[9]=f; vaBuf[10]=h;
  vaDC->color=c;
  GrFillPoly3(vaDC,4,vaBuf);
}

U0 VTri(I64 c,I64 x,I64 y,I64 a,I64 b,I64 d,I64 e)
{
  vaBuf[0]=x; vaBuf[1]=y; vaBuf[3]=a; vaBuf[4]=b;
  vaBuf[6]=d; vaBuf[7]=e;
  vaDC->color=c;
  GrFillPoly3(vaDC,3,vaBuf);
}

I64 VMix(I64 a,I64 b,I64 p)
{
  if (p<1) return a;
  if (p>=65535) return b;
  vaDC->dither_probability_u16=p;
  return ROPF_PROBABILITY_DITHER+(b<<16)+a;
}

U0 VStar(I64 x,I64 y,I64 s)
{
  VLine(WHITE,x-s,y,x+s,y);
  VLine(WHITE,x,y-s-2,x,y+s+2);
  VRect(WHITE,x-1,y-1,3,3);
}

// Car coordinates: X right, Y up, Z towards the hood.
// Keep rotated points for lighting and separate perspective screen points.
F64 vx3[128],vy3[128],vz3[128],vCos,vSin,vPitch,vDip,vScale;
I64 vx2[128],vy2[128],vOrgX,vOrgY;
U0 VPoint(I64 i,F64 x,F64 y,F64 z)
{
  F64 u=z*vCos-x*vSin,m;
  vx3[i]=x*vCos+z*vSin;
  vy3[i]=y*vPitch+u*vDip;
  vz3[i]=u*vPitch-y*vDip;
  m=vScale*560.0/(560.0+vz3[i]);
  vx2[i]=vOrgX+ToI64(m*vx3[i]);
  vy2[i]=vOrgY-ToI64(m*vy3[i]);
}

U0 VPair(I64 i,F64 x,F64 y,F64 z)
{
  VPoint(i,-x,y,z);
  VPoint(i+1,x,y,z);
}

// Cross two edges in camera space. Face the normal toward the eye,
// then dot it with the moving unit light vector. Ramp from the shadow
// color through the base paint to a highlight using the native CDC.
I64 VLight(I64 mat,I64 a,I64 b,I64 c)
{
  F64 dx=vx3[b]-vx3[a],dy=vy3[b]-vy3[a],dz=vz3[b]-vz3[a];
  F64 ex=vx3[c]-vx3[a],ey=vy3[c]-vy3[a],ez=vz3[c]-vz3[a];
  F64 nx=dy*ez-dz*ey,ny=dz*ex-dx*ez,nz=dx*ey-dy*ex;
  F64 n=Sqrt(nx*nx+ny*ny+nz*nz),d;
  I64 p;
  if (n<0.001) return BLACK;
  d=(nx*vaLX+ny*vaLY+nz*vaLZ)/n;
  if (nx*vx3[a]+ny*vy3[a]+nz*(vz3[a]+560.0)>0.0) d=-d;
  p=ToI64(65535.0*d);
  if (mat==-1) {
    if (p<0) return VMix(RED,PURPLE,-p);
    if (p<46000) return VMix(RED,LTRED,p*10/7);
    return VMix(LTRED,YELLOW,(p-46000)*2);
  }
  if (mat==-2) return VMix(BLACK,LTBLUE,6500+p/2);
  if (mat==-3) return VMix(DKGRAY,WHITE,21000+p*2/3);
  if (mat==-4) return VMix(BLACK,DKGRAY,3500+p/3);
  return VMix(PURPLE,LTPURPLE,10000+p*3/4);
}

U0 VFace(I64 mat,I64 a,I64 b,I64 c,I64 d)
{
  if (mat<0) mat=VLight(mat,a,b,c);
  VQuad(mat,vx2[a],vy2[a],vx2[b],vy2[b],vx2[c],vy2[c],vx2[d],vy2[d]);
}

U0 VBand(I64 mat,I64 i,I64 j)
{
  VFace(mat,i,i+1,j+1,j);
}

U0 VSeam(I64 c,I64 a,I64 b)
{
  VLine(c,vx2[a],vy2[a],vx2[b],vy2[b]);
}

// Beveled tire, alloy rim and rotating five-spoke hub.
U0 VWheel(I64 side,I64 z,F64 spin)
{
  I64 i,k;
  F64 a,b,u,v,lip=47.3;
  if (z>0) lip=44.3;
  for (i=0;i<16;i++) {
    a=i*0.39269908;
    u=Cos(a); v=Sin(a);
    VPoint(48+i,side*32,13+13*u,z+13*v);
    VPoint(64+i,side*(lip-1),13+13*u,z+13*v);
    VPoint(80+i,side*(lip-0.5),13+10*u,z+10*v);
    VPoint(96+i,side*lip,13+8*u,z+8*v);
  }
  for (i=0;i<16;i++) {
    k=(i+1)%16;
    if ((side*vSin<0.083 || i>=6 && i<=9) &&
        vz3[64+i]+vz3[64+k]<vz3[64]+vz3[72])
      VFace(-4,48+i,48+k,64+k,64+i);
  }
  if (side*vSin<0.083) return;
  VPoint(112,side*lip,13,z);
  for (i=0;i<16;i++) {
    k=(i+1)%16;
    VTri(BLACK,vx2[112],vy2[112],vx2[64+i],vy2[64+i],vx2[64+k],vy2[64+k]);
  }
  for (i=0;i<16;i++) {
    k=(i+1)%16;
    VFace(BLACK,64+i,64+k,80+k,80+i);
    VFace(-3,80+i,80+k,96+k,96+i);
    VTri(BLACK,vx2[112],vy2[112],vx2[96+i],vy2[96+i],vx2[96+k],vy2[96+k]);
  }
  for (i=0;i<5;i++) {
    a=spin+i*1.25663706; b=a+0.38;
    VPoint(113,side*lip,13+8*Cos(a),z+8*Sin(a));
    VPoint(114,side*lip,13+8*Cos(b),z+8*Sin(b));
    VTri(LTGRAY,vx2[112],vy2[112],vx2[113],vy2[113],vx2[114],vy2[114]);
    VSeam(WHITE,112,113);
  }
  vaDC->color=YELLOW;
  GrFillCircle(vaDC,vx2[112],vy2[112],0,ToI64(vScale*3));
}

// Project a recessed wheel well at the body surface. Draw its lip
// and the fender over the wheel, then close the rear of the car.
U0 VArch(I64 side,I64 z)
{
  I64 i,c;
  F64 a,y,w,h,u,v;
  if (side*vSin<0.083) return;
  if (z>0) w=45; else w=48;
  for (i=0;i<=10;i++) {
    a=(i-5)*0.388;
    u=Cos(a); v=Sin(a);
    y=13+11.8*u;
    if (z>0) h=28-3*v; else h=31-v;
    VPoint(48+i,side*w,y,z+13.7*v);
    VPoint(64+i,side*(w+0.2),y+2*u,z+15.7*v);
    VPoint(80+i,side*(w-1.5),h,z+16.5*v);
    VPoint(96+i,side*(w-1.8),y,z+13.7*v);
  }
  for (i=0;i<10;i++) {
    if (i<5) VFace(BLACK,96+i,97+i,49+i,48+i);
    VFace(-1,64+i,65+i,81+i,80+i);
    if (i<5) c=RED; else c=LTRED;
    VFace(c,48+i,49+i,65+i,64+i);
    VSeam(BLACK,48+i,49+i);
    VSeam(LTRED,64+i,65+i);
  }
}

// Project the stencil onto the sloping plate, including the side view.
U0 VPlate()
{
  U8 *glyphs="AAOAA>AAA>@@@@OA:444?@@@?";
  I64 i,j,k,x,y,bit;
  F64 u,v;
  if (vScale<1.8) {
    x=(vx2[112]+vx2[115])/2;
    y=(vy2[112]+vy2[115])/2;
    VText(BLACK,x-8,y-4,"VI");
    return;
  }
  for (k=0;k<5;k++)
    for (j=0;j<5;j++) {
      bit=glyphs[k*5+j]-48;
      for (i=0;i<5;i++)
        if (bit&(16>>i)) {
          u=(1.6+k*6+i)/32.0;
          if (k==4) u+=0.045;
          v=(j+1.65)/8.0;
          x=vx2[112]+ToI64(u*(vx2[113]-vx2[112])+v*(vx2[114]-vx2[112]));
          y=vy2[112]+ToI64(u*(vy2[113]-vy2[112])+v*(vy2[114]-vy2[112]));
          VRect(BLACK,x,y,2,3);
        }
    }
}

U0 VCar(I64 x,I64 y,F64 scale,F64 angle,F64 tilt,F64 spin)
{
  I64 i,j,r=1,h,s=1;
  vOrgX=x; vOrgY=y; vScale=scale;
  vCos=Cos(angle); vSin=Sin(angle); vPitch=Cos(tilt); vDip=Sin(tilt);
  if (angle<0) {r=0; s=-1;}
  // Pairs from the front splitter over the roof to the rear diffuser.
  VPair(0,41,7,95);  VPair(2,43,17,96);
  VPair(4,42,23,90); VPair(6,44,31,40);
  VPair(8,38,32,36); VPair(10,31,52,8);
  VPair(12,32,53,-24); VPair(14,39,35,-62);
  VPair(16,46,34,-85); VPair(18,46,30,-94);
  VPair(20,46,19,-94); VPair(22,47,15,-95);
  VPair(24,44,9,-90); VPair(26,42,7,-88);
  VPair(28,47,31,-51); VPair(30,47,18,-49);
  VPair(32,43,8,39); VPair(34,45,19,42);
  VPair(36,48,32,-70); VPair(38,48,18,-70);
  VPair(40,44,30,34); VPair(42,44,30,-47);
  VPair(44,55,0,-99); VPair(46,53,0,94);
  VBand(BLACK,44,46);
  VWheel(-s,-62,spin);
  if (s*vSin<0.083) VWheel(s,-62,spin);
  VBand(BLACK,0,26);
  VBand(-1,2,4); VBand(-1,4,6); VBand(WHITE,6,8);
  VFace(-1,2+r,4+r,6+r,34+r);
  VFace(-5,0+r,2+r,34+r,32+r);
  VFace(-1,6+r,8+r,14+r,28+r);
  VFace(-1,34+r,6+r,28+r,30+r);
  VFace(-5,32+r,34+r,30+r,26+r);
  VFace(-1,28+r,36+r,38+r,30+r);
  VFace(-1,36+r,16+r,18+r,38+r);
  VFace(-5,38+r,18+r,22+r,26+r);
  VFace(-5,38+r,26+r,30+r,28+r);
  VSeam(YELLOW,2+r,34+r); VSeam(LTRED,34+r,30+r);
  VSeam(LTRED,30+r,38+r); VSeam(LTPURPLE,32+r,26+r);
  // Deep side intake and slats.
  VPoint(112,s*47,26,-42); VPoint(113,s*46,24,8);
  VPoint(114,s*46,17,-5); VPoint(115,s*47,15,-39);
  VFace(BLACK,112,113,114,115);
  VSeam(LTRED,112,113);
  for (i=0;i<3;i++) {
    VPoint(116,s*47,17+i*3,-39);
    VPoint(117,s*46,18+i*2,-8+i*5);
    VSeam(RED,116,117);
  }
  VBand(-2,8,10); VBand(-1,10,12);
  VFace(-2,8+r,10+r,12+r,14+r);
  VSeam(WHITE,8+r,10+r); VSeam(LTRED,10+r,12+r);
  VSeam(BLACK,8+r,14+r); VSeam(YELLOW,6+r,28+r);
  VPoint(112,s*38,33,28); VPoint(113,s*32,50,5);
  VPoint(114,s*33,50,-3); VPoint(115,s*38,33,12);
  VFace(LTBLUE,112,113,114,115); VSeam(LTCYAN,112,113);
  VPoint(116,s*36,33,-17); VPoint(117,s*32,52,-13);
  VSeam(BLACK,116,117);
  VBand(-2,12,14);
  // Venetian blind rear glass.
  for (i=0;i<5;i++) {
    h=32+i;
    VPair(112,h,51-i*3,-29-i*7);
    VPair(114,h+1,49-i*3,-33-i*7);
    VBand(BLACK,112,114); VSeam(LTBLUE,112,113);
  }
  VSeam(YELLOW,12,13);
  VFace(-1,12+r,14+r,36+r,28+r);
  VSeam(LTRED,12+r,36+r);
  if (s*vSin>=0.083) {
    VWheel(s,61,spin); VArch(s,61);
    VWheel(s,-62,spin); VArch(s,-62);
  }
  VBand(-1,14,16);
  VBand(-1,16,18); VBand(BLACK,18,20);
  VBand(-1,20,22); VBand(-5,22,24); VBand(BLACK,24,26);
  VSeam(LTRED,16,17); VSeam(YELLOW,18,19);
  VSeam(LTRED,22,23);
  for (i=-1;i<=1;i+=2) {
    for (j=0;j<3;j++) {
      h=i*(17+9*j);
      VPoint(112,h,28,-95); VPoint(113,h+7*i,28,-95);
      VPoint(114,h+7*i,21,-95); VPoint(115,h,21,-95);
      VFace(LTRED,112,113,114,115); VSeam(YELLOW,112,113);
    }
    for (j=0;j<2;j++) {
      h=i*(28+7*j);
      VPoint(112,h,13,-94); VPoint(113,h+i*5,13,-94);
      VPoint(114,h+i*5,9,-94); VPoint(115,h,9,-94);
      VFace(BLACK,112,113,114,115); VSeam(WHITE,112,113);
    }
  }
  VPair(112,15,29,-95); VPair(114,15,19,-95); VBand(YELLOW,112,114);
  VPlate;

  // Wing and side mirrors.
  for (i=-1;i<=1;i+=2) {
    VPoint(112,i*29,34,-80); VPoint(113,i*31,43,-88);
    VPoint(114,i*35,43,-88); VPoint(115,i*33,34,-80);
    VFace(BLACK,112,113,114,115);
    VPoint(112,i*43,32,24); VPoint(113,i*54,35,24);
    VPoint(114,i*52,39,24); VPoint(115,i*45,39,24);
    VFace(RED,112,113,114,115); VSeam(YELLOW,114,115);
  }
  VPair(112,48,43,-84); VPair(114,49,44,-94); VPair(116,49,41,-94);
  VBand(-1,112,114); VBand(BLACK,114,116); VSeam(LTRED,114,115);
}

// Hand-cut five-column lettering. Each row stores a mask plus ASCII 48.
U0 VType(U8 *s,I64 x,I64 y,I64 w,I64 h,I64 ink,I64 heavy)
{
  U8 *bits=">AAOAAANAANAAN?@@@@@?NAAAAANO@@N@@OO@@N@@@?@@GAA?AAAOAAAO44444O72222B<ABDHDBA@@@@@@OAKEEAAAAIIECCA>AAAAA>NAAN@@@>AAAEB=NAANDBA?@@>11NO444444AAAAAA>AAAAA:4AAAEEKAAA:4:AAAA:4444O1248@O>ACEIA>4<4444>>A1248ON11>11N26:BO22O@@N11N>@@NAA>O124888>AA>AA>>AA?11>";
  I64 k=0,n,i,j,r,b,c,sl;
  while (*s) {
    n=*s-65;
    if (*s>=48 && *s<=57) n=*s-22;
    if (n>=0 && n<36)
      for (i=0;i<7;i++) {
        r=bits[7*n+i]-48;
        c=ink;
        if (ink<0) {
          if (i<2) c=WHITE;
          else if (i<4) {
            if (ink==-1) c=YELLOW; else c=LTCYAN;
          } else {
            if (ink==-1) c=LTRED; else c=LTBLUE;
          }
        }
        sl=(6-i)*h/4;
        for (j=0;j<5;j++) if (r&(16>>j)) {
          b=j;
          while (j<4 && (r&(8>>j))) j++;
          VRect(c,x+k+sl+b*w,y+i*h,(j-b+1)*w+heavy,h+heavy);
        }
      }
    s++;
    k+=6*w;
  }
}

U0 VLogo()
{
  I64 i;
  VQuad(BLACK,77,53,445,53,428,125,59,125);
  VQuad(BLACK,112,15,450,15,439,61,101,61);
  for (i=8;i>=0;i-=4) {
    VType("GRAND THEFT",112,18+i,5,4,BLACK,5);
    VType("AUTOEXEC",54,54+i,8,8,BLACK,7);
  }
  VType("GRAND THEFT",114,19,5,4,WHITE,1);
  VType("AUTOEXEC",57,61,8,8,PURPLE,3);
  VType("AUTOEXEC",57,56,8,8,-1,2);
  VQuad(BLACK,461,10,582,10,554,129,433,129);
  // Oversized chrome Roman numeral.
  VQuad(BLUE,459,20,477,20,481,117,461,117);
  VQuad(BLUE,462,117,510,20,533,20,482,117);
  VQuad(BLUE,544,20,566,20,544,117,520,117);
  for (i=0;i<3;i++) {
    I64 c=LTCYAN;
    if (!i) c=WHITE;
    if (i==2) c=LTBLUE;
    VQuad(c,456+i*2,16+i*32,476+i*2,16+i*32,478+i*2,48+i*32,458+i*2,48+i*32);
    VQuad(c,509-i*16,16+i*32,530-i*16,16+i*32,514-i*16,48+i*32,493-i*16,48+i*32);
    VQuad(c,541-i*8,16+i*32,563-i*8,16+i*32,555-i*8,48+i*32,533-i*8,48+i*32);
  }
  VStar(545,18,5);
  VStar(96,58,3);
}
// Split trunks and eight bent fronds. The pale edge catches the sun.
U0 VPalm(I64 x,I64 y,I64 h,I64 dir)
{
  I64 i,u,v,a,b,l,j,w=h/24;
  if (h<20) return;
  x+=h*dir/9;
  VQuad(BLACK,x-dir*h/9-w,y,x-dir*h/9+w,y,x+w/3,y-h,x-w/3,y-h);
  VLine(PURPLE,x-dir*h/9+w,y,x+w/3,y-h);
  y-=h;
  for (i=-1;i<=1;i+=2) {
    for (j=0;j<4;j++) {
      l=h*(12+j*4)/54;
      if (j==3) l=h/3;
      u=x+i*l/2; v=y+h*(j*5-11)/48;
      a=x+i*l; b=v+h*(j+2)/28;
      if (!j) { a-=i*h/14; b-=h/11; }
      VTri(BLACK,x,y,u,v-w,u,v+w);
      VTri(BLACK,u,v-w,a,b,u,v+w);
      VLine(BLACK,x,y,u,v);
      if (h>68) {
        VLine(PURPLE,x,y-1,u,v-w);
        VTri(BLACK,u,v,u-i*w/2,v+w*2,u+i*w,v);
        VTri(BLACK,u+i*w,v+w/2,u+i*w,v+w*2,u+i*w*2,v+w/2);
        VTri(BLACK,u-i*w,v+w/2,u-i*w*2,v+w*2,u,v);
      }
    }
  }
  VRect(BLACK,x-w,y-w,2*w,2*w);
}

U0 VSky(I64 h,I64 sun)
{
  I64 i,j,x,y,c,w,k,r,f,b,p;
  VRect(BLACK,0,0,640,h);
  for (i=0;i<h;i+=3) {
    p=i*256/h;
    if (p<75) c=VMix(BLACK,BLUE,p*850);
    else if (p<150) c=VMix(BLUE,PURPLE,(p-75)*870);
    else if (p<197) c=VMix(PURPLE,LTPURPLE,(p-150)*1370);
    else c=VMix(LTPURPLE,LTRED,(p-197)*1110);
    VRect(c,0,i,640,3);
  }
  for (i=0;i<101;i++) {
    x=(i*i*7+173*i+16)%639; y=(311*i+31)%(h*2/3);
    if (i%9==0) VStar(x,y,1);
    else VRect(LTGRAY,x,y,1,1);
  }
  for (i=0;i<14;i++) {
    x=i*173%640; y=h-27-i*17%65;
    VTri(LTPURPLE,x-60,y,x+31,y-3,x+50,y);
    VLine(LTRED,x-12,y+4,x+66,y+4);
  }
  // Banded setting sun.
  r=h*39/100;
  for (i=-r;i<r;i++) {
    w=ToI64(Sqrt(r*r-i*i));
    if (i<0 || i%10>i/14) {
      c=YELLOW;
      if (i<1-r/2) c=WHITE;
      if (i>r/4) c=LTRED;
      VLine(c,sun-w,h-r*7/10+i,sun+w,h-r*7/10+i);
    }
  }
  // Two layers of waterfront towers.
  for (i=-3;i<53;i++) {
    x=i*14-13+vaSky/2; b=10+((i*i*7+13*i+1)%39);
    if (AbsI64(x-sun)<104) b=b/3;
    VRect(PURPLE,x,h-b,19,b);
    VRect(RED,x+13,h-b,4,b);
  }
  for (i=-3;i<35;i++) {
    x=i*23-17+vaSky; w=14+(i*17)%19;
    b=20+((i*i*13+i*73)%82);
    if (AbsI64(x-sun)<92) b=b/5;
    else if (AbsI64(x-sun)<165) b=b/2;
    y=h-b;
    VRect(BLACK,x,y,w,b);
    if (i%3==0) {
      VRect(BLACK,x+3,y-6,w-7,7);
      VLine(BLACK,x+6,y-21,x+6,y);
      VRect(LTRED,x+5,y-21,3,2);
    }
    f=x+w-4;
    if (x>sun) f=x;
    VRect(BLUE,f,y,4,b);
    if (i%4==1) {
      VRect(LTCYAN,f,y,2,b-2);
      VRect(LTCYAN,x,y,w,2);
    }
    if (i%2) c=YELLOW; else c=LTPURPLE;
    for (j=4;j<b-2;j+=6) {
      if (i%4==2) VRect(LTBLUE,x+3,y+j,w-7,1);
      else for (k=4;k<w-4;k+=5)
        if ((j*k+i*17)%11<5) VRect(c,x+k,y+j,2,2);
    }
  }
  VRect(BLUE,0,h,640,98);
  VLine(LTPURPLE,0,h,639,h);
  for (i=0;i<145;i++) {
    x=(i*137+ToI64(7.0*Sin(vaClock*2+i)))%640; y=h+1+i*29%60;
    if (i%2) c=LTBLUE; else c=PURPLE;
    if (AbsI64(x-sun)<70) c=YELLOW;
    VRect(c,x,y,5+i%23,1);
  }
}

U0 VCover()
{
  I64 i;
  F64 yaw=0.94+0.20*Sin(vaClock*0.75),d;
  vaSky=0; VSky(220,365);
  VRect(BLACK,0,262,640,218);
  for (i=-10;i<=10;i++)
    VLine(PURPLE,320+55*i,262,320+220*i,479);
  for (i=0;i<8;i++) VLine(BLUE,0,262+4*i*i,639,262+4*i*i);
  VRect(LTPURPLE,0,261,640,2);
  VPalm(-5,276,190,1); VPalm(65,268,105,-1);
  VPalm(626,276,183,-1); VPalm(550,268,81,1);
  VLogo;
  VRect(BLACK,174,134,292,21);
  VCenter(LTCYAN,140,"C H O R E   C H A S E   /   ENDLESS");
  vaLX=(ms.pos.x-320)/310.0+0.5*Cos(vaClock*1.1);
  vaLY=0.87+(240-ms.pos.y)/340.0;
  vaLZ=-0.43;
  d=Sqrt(vaLX*vaLX+vaLY*vaLY+vaLZ*vaLZ);
  vaLX/=d; vaLY/=d; vaLZ/=d;
  VCar(317,323,2.41,yaw,0.22+0.033*Sin(vaClock*0.9),0);
  VRect(BLACK,0,399,640,81);
  VCenter(WHITE,404,"Dodge cops, chores and junk. Six disks in a row fix a strike.");
  VQuad(PURPLE,163,422,489,422,481,454,155,454);
  VQuad(LTPURPLE,160,419,486,419,478,451,152,451);
  VQuad(BLACK,162,421,483,421,476,449,155,449);
  VType("SPACE TO HOTWIRE",178,424,3,3,YELLOW,0);
  if (ToI64(vaClock*3)%2) { VStar(140,435,3); VStar(500,435,3); }
  VCenter(LTCYAN,464,"A/D  steer      3 strikes and you're out      M  sound      ESC  exit");
}

// A station at distance z projects to q=1/(1+1.95*z).
// q=1 at the player's wheels. Curvature fades into the local tangent
// there. The same center line drives the stripes, signs and all pickups.
I64 VRoadX(F64 q)
{
  F64 t=1.0-q;
  if (t<0) t=0;
  return 320+ToI64(t*t*(vaBend*(1.0+1.65*q)+vaSweep*t)-40.0*vaX*q);
}

U0 VStripe(F64 a,F64 b,I64 off,I64 size,I64 c)
{
  I64 x=VRoadX(a)+ToI64(a*off),y=159+ToI64(231*a);
  I64 u=VRoadX(b)+ToI64(b*off),v=159+ToI64(231*b);
  VQuad(c,x,y,x+ToI64(size*a),y,u+ToI64(size*b),v,u,v);
}

U0 VArrow(I64 x,I64 y,I64 k,F64 q)
{
  I64 w=ToI64(26*q),h=ToI64(64*q),u=ToI64(17*q);
  VRect(LTGRAY,x-w/8,y-h,1+w/4,h);
  y-=h;
  VRect(BLACK,x-w-1,y-w-1,2*w+3,2*w+3);
  VRect(YELLOW,x-w,y-w,2*w+1,2*w+1);
  {
    VQuad(BLACK,x-k*u,y-u,x,y-u,x+k*u,y,x,y);
    VQuad(BLACK,x,y,x+k*u,y,x,y+u,x-k*u,y+u);
  }
}

U0 VBeach()
{
  I64 i,j,x,y,h,s,k;
  F64 z,a,b,f,t=vaDist*0.51+0.47;
  vaBend=174.0*Sin(t)+48.0*Sin(0.53*t+0.2);
  vaSweep=67.0*Cos(t);
  vaTurn=1;
  if (vaBend<0) vaTurn=-1;
  vaSky=-ToI64(42*Sin(t-0.5));
  VSky(159,325+vaSky*2);
  VRect(BLUE,0,213,640,267);
  for (i=0;i<11;i++) {
    y=215+i*i*2;
    VLine(PURPLE,0,y,639,y);
  }
  // Subdivide in screen space. Even the far part of a hairpin curves.
  for (i=0;i<36;i++) {
    a=i*0.04; b=(i+1)*0.04;
    VStripe(a,b,-290,580,DKGRAY);
    VStripe(a,b,-275,550,VMix(BLACK,DKGRAY,7500));
    for (j=-1;j<=1;j+=2) {
      VStripe(a,b,j*278-7,14,LTPURPLE);
      VStripe(a,b,j*260-2,4,YELLOW);
      VStripe(a,b,j*134-1,2,DKGRAY);
    }
  }
  f=vaDist*5;
  f-=Floor(f);
  for (i=34;i>=-1;i--) {
    z=(i-f)*0.2;
    if (z>=-0.267) {
      a=1.0/(1.0+1.95*z);
      if (a>1.41) a=1.41;
      b=1.0/(1.0+1.95*(z+0.11));
      for (k=0;k<3;k++) {
        t=b+(a-b)/(3.0-k);
        VStripe(b,t,-256,512,VMix(BLACK,DKGRAY,2600));
        for (j=-1;j<=1;j+=2) {
          VStripe(b,t,91*j-3,6,WHITE);
          VStripe(b,t,278*j-7,14,LTCYAN);
        }
        b=t;
      }
    }
  }
  // Palm-lined causeway and reflective chevrons on the outside edge.
  f=vaDist*2.0;
  k=ToI64(Floor(f));
  f-=Floor(f);
  for (i=10;i>=0;i--) {
    z=(i-f)*0.5;
    if (z>=-0.149) {
      a=1.0/(1.0+1.95*z);
      for (j=-1;j<=1;j+=2) {
        x=VRoadX(a)+ToI64(a*338*j); y=159+ToI64(a*231);
        h=ToI64(218*a);
        if (x>-102 && x<742) {
          if ((k+i)%2==0) VPalm(x,y,h,-j);
          s=ToI64(10*a);
          VRect(BLUE,x-s,y-s*4,2*s,s*4);
          VRect(LTPURPLE,x-s,y-s*4,2*s,s);
          VRect(WHITE,x-s,y-s*4,2*s,1);
          if (j==-vaTurn && Abs(vaBend)>54 && a>0.16)
            VArrow(VRoadX(a)+ToI64(309*a*j),y,vaTurn,a);
        }
      }
    }
  }
}

// Screen-facing roadside objects. Local coordinates are percentages.
I64 voX,voY;
F64 voSize;
U0 VBlock(I64 c,I64 x,I64 y,I64 w,I64 h)
{
  I64 l=ToI64(x*voSize),t=ToI64(y*voSize);
  VRect(c,voX+l,voY+t,ToI64((x+w)*voSize)-l,ToI64((y+h)*voSize)-t);
}

U0 VPanel(I64 c,I64 top,I64 h,I64 a,I64 b)
{
  I64 w=ToI64(a*voSize),v=ToI64(b*voSize);
  I64 y=voY+ToI64(top*voSize),z=voY+ToI64((top+h)*voSize);
  VQuad(c,voX-w,y,voX+w,y,voX+v,z,voX-v,z);
}

U0 VCop(I64 x,I64 y,F64 q)
{
  I64 i,a=LTRED,b=LTCYAN;
  voX=x; voY=y; voSize=q*1.37;
  if (ToI64(vaClock*8)%2) { a=LTCYAN; b=LTRED; }
  VPanel(BLACK,-10,13,62,50);
  VBlock(DKGRAY,-45,-18,13,18); VBlock(DKGRAY,32,-18,13,18);
  VPanel(WHITE,-53,23,28,43);
  VPanel(BLACK,-50,17,26,37);
  VPanel(VMix(BLUE,LTCYAN,17000),-49,15,24,33);
  VBlock(BLACK,-1,-49,2,15);
  VBlock(WHITE,-52,-34,104,4);
  VBlock(BLACK,-24,-62,48,9);
  VBlock(a,-23,-61,21,8); VBlock(b,2,-61,21,8);
  VBlock(WHITE,-20,-60,13,2); VBlock(WHITE,6,-60,13,2);
  VPanel(LTGRAY,-33,10,43,48); VPanel(BLUE,-32,9,22,27);
  VPanel(WHITE,-24,15,48,46); VPanel(BLACK,-22,11,46,45);
  VPanel(DKGRAY,-10,5,47,45);
  for (i=-1;i<=1;i+=2) {
    VBlock(YELLOW,i*35-8,-21,16,8);
    VBlock(WHITE,i*35-7,-20,14,4);
    VBlock(LTGRAY,21*i-2,-24,4,17);
  }
  VBlock(a,-17,-21,7,4); VBlock(b,10,-21,7,4);
  VBlock(LTGRAY,-16,-15,32,2);
  if (q>0.41) VText(WHITE,x-12,y-ToI64(38*q)-4,"COP");
  if (q>0.24) VStar(x-ToI64(21*q),y-ToI64(80*q),2);
}

U0 VFloppy(I64 x,I64 y,F64 q)
{
  I64 c=YELLOW;
  voX=x; voY=y; voSize=q;
  VPanel(PURPLE,-6,9,28,40); VPanel(LTPURPLE,-5,4,23,29);
  voY-=ToI64(q*(23+7*Sin(vaClock*5)));
  if (ToI64(vaClock*7)%2) c=WHITE;
  VBlock(c,-44,-87,88,87); VBlock(BLACK,-41,-84,82,81);
  VBlock(LTCYAN,-38,-81,76,75); VBlock(BLUE,-35,-81,73,72);
  VBlock(DKGRAY,-23,-81,49,30); VBlock(WHITE,-21,-81,43,27);
  VBlock(BLACK,7,-79,10,22);
  VBlock(WHITE,-28,-43,56,34); VBlock(LTRED,-28,-43,56,7);
  VBlock(BLACK,-15,-31,30,4); VBlock(BLACK,-15,-22,20,3);
  VBlock(WHITE,-36,-17,4,5); VBlock(WHITE,32,-17,4,5);
  if (q>0.19) VStar(x+ToI64(43*q),voY-ToI64(84*q),3);
}

// Girlfriend checkpoints. Use the same portrait for the incoming
// call and the character behind the striped lane barrier.
U0 VHeart(I64 x,I64 y,I64 c)
{
  VBlock(c,x-5,y-3,4,2); VBlock(c,x+1,y-3,4,2);
  VBlock(c,x-6,y-1,12,4);
  VBlock(c,x-5,y+3,10,1); VBlock(c,x-4,y+4,8,1);
  VBlock(c,x-3,y+5,6,1); VBlock(c,x-2,y+6,4,1);
  VBlock(c,x-1,y+7,2,1); VBlock(WHITE,x-4,y-2,2,2);
}

U0 VPortrait(I64 style)
{
  I64 hair=YELLOW,shade=BROWN,tint=LTRED,clip=LTPURPLE;
  I64 skin=WHITE,s,blink=ToI64(vaClock*6)%15;
  if (style==1) {hair=RED; shade=PURPLE; tint=BROWN; clip=LTCYAN;}
  if (style==2) {hair=BLUE; shade=BLACK; tint=BROWN; clip=YELLOW; skin=LTRED;}
  // Hair, curls, earrings, cheeks and bangs.
  VBlock(BLACK,-10,-24,20,3); VBlock(BLACK,-13,-22,26,6);
  VBlock(BLACK,-15,-18,30,19); VBlock(BLACK,-17,-9,34,10);
  VBlock(shade,-14,-18,28,18); VBlock(shade,-10,-23,20,4);
  VBlock(hair,-9,-23,18,3); VBlock(hair,-12,-21,24,7);
  VBlock(hair,-14,-17,28,10);
  if (style==1) {
    VBlock(BLACK,9,-24,9,9); VBlock(hair,10,-23,7,7);
    VBlock(clip,10,-18,5,2);
  }
  VBlock(BLACK,-10,-15,20,11); VBlock(BLACK,-8,-4,16,3);
  VBlock(BLACK,-5,-1,10,3);
  VBlock(tint,-9,-14,18,10); VBlock(tint,-7,-5,14,3);
  VBlock(skin,-7,-14,14,11); VBlock(skin,-4,-3,8,4);
  for (s=-1;s<=1;s+=2) {
    VBlock(hair,s*12-2,-8,3,6);
    VBlock(YELLOW,s*10-1,-6,2,3); VBlock(WHITE,s*10-1,-6,1,1);
    VBlock(BLACK,s*5-2,-11,4,1);
    VBlock(BLACK,s*3-1,-10,3,1);
    VBlock(BLACK,s*5-2,-8,4,1);
    if (blink) { VBlock(BLACK,s*4-1,-8,2,3); VBlock(LTCYAN,s*4,-8,1,1); }
    VBlock(LTPURPLE,s*6-1,-5,2,1);
  }
  VBlock(RED,-2,-3,4,1);
  if (ToI64(vaClock*7)%2) VBlock(RED,-1,-2,2,2);
  VBlock(shade,-10,-19,18,5); VBlock(shade,-10,-15,7,2);
  VBlock(hair,-9,-20,16,5); VBlock(hair,-11,-17,6,4);
  VBlock(WHITE,-10,-19,4,1); VBlock(WHITE,-6,-21,6,1);
  VBlock(clip,6,-20,3,5); VBlock(clip,8,-18,4,3);
  VBlock(WHITE,8,-18,2,2);
}

U0 VDate(I64 x,I64 y,F64 q,I64 style)
{
  I64 i,b=ToI64(Sin(vaClock*9)*3);
  voX=x; voY=y; voSize=q*2.58;
  VPanel(BLACK,-4,5,30,24);
  VBlock(BLACK,-14,-31,28,20); VBlock(LTPURPLE,-13,-29,26,15);
  VBlock(PURPLE,7,-26,5,13);
  VBlock(WHITE,-4,-28,8,4); VBlock(WHITE,-2,-24,4,2);
  VBlock(BLACK,-22,-25,10,7); VBlock(LTRED,-21,-24,8,5);
  // Broom with a waving yellow brush.
  VBlock(BLACK,-23,-46+b,4,40); VBlock(YELLOW,-22,-46+b,2,39);
  VBlock(BLACK,-28,-52+b,14,11); VBlock(YELLOW,-27,-51+b,12,9);
  VBlock(BROWN,-26,-48+b,10,2); VBlock(BROWN,-25,-51+b,2,3);
  VBlock(BROWN,-20,-51+b,2,3);
  VBlock(BLACK,-25,-26+b,8,8); VBlock(WHITE,-24,-25+b,6,6);
  VBlock(BLACK,12,-25,11,7); VBlock(LTRED,13,-24,9,5);
  VBlock(BLACK,19,-32,5,10); VBlock(WHITE,20,-33,3,10);
  VBlock(BLACK,18,-35,7,7); VBlock(WHITE,19,-34,5,5);
  VHeart(21,-44-b,LTRED);
  voY=y-ToI64((27+b/3)*voSize);
  VPortrait(style);
  voY=y;
  VBlock(BLACK,-25,-14,5,14); VBlock(BLACK,20,-14,5,14);
  VBlock(LTGRAY,-24,-13,3,12); VBlock(LTGRAY,21,-13,3,12);
  VBlock(BLACK,-30,-18,60,13); VBlock(WHITE,-29,-17,58,11);
  for (i=-25;i<=23;i+=12) {
    VBlock(LTPURPLE,i,-16,6,4);
    VBlock(LTPURPLE,i-2,-12,6,3);
    VBlock(LTPURPLE,i-4,-9,6,2);
  }
  VBlock(PURPLE,-8,-19,16,15);
  VHeart(0,-14,LTRED);
}

U0 VWorks(I64 x,I64 y,F64 q)
{
  I64 s,i,c=YELLOW;
  voX=x; voY=y; voSize=q*1.33;
  VPanel(BLACK,-6,10,65,52);
  for (s=-1;s<=1;s+=2) {
    VBlock(BLACK,32*s-6,-56,12,56); VBlock(DKGRAY,32*s-4,-54,8,52);
    VBlock(WHITE,32*s-4,-54,2,52);
    if (ToI64(vaClock*5)%2) c=LTRED;
    VBlock(BLACK,32*s-8,-64,16,14);
    VBlock(c,32*s-6,-62,12,11); VBlock(WHITE,32*s-4,-61,6,4);
    if (c==YELLOW && q>0.4) VStar(x+ToI64(s*32*voSize),y-ToI64(60*voSize),3);
  }
  VBlock(BLACK,-51,-52,102,35); VBlock(YELLOW,-49,-50,98,31);
  VBlock(WHITE,-48,-50,96,4); VBlock(BROWN,-48,-25,96,5);
  for (i=-32;i<=44;i+=23) {
    VBlock(RED,i-4,-46,11,5); VBlock(RED,i-8,-41,11,5);
    VBlock(RED,i-12,-36,11,5); VBlock(RED,i-16,-31,11,5);
  }
  for (s=-1;s<=1;s+=2) {
    voX=x+ToI64(47*voSize*s);
    VPanel(BLACK,-34,32,4,15); VPanel(LTRED,-32,30,3,12);
    VPanel(WHITE,-22,6,6,8); VPanel(WHITE,-12,5,9,11);
    VBlock(RED,-15,-5,30,4); VBlock(YELLOW,-14,-5,27,1);
  }
}

U0 VWash(I64 x,I64 y,F64 q)
{
  I64 i,u,v;
  voX=x; voY=y; voSize=q*1.35;
  VPanel(BLUE,-8,14,46,54); VPanel(LTCYAN,-5,6,42,48);
  voX+=ToI64(Sin(vaClock*26)*q*4);
  VBlock(BLACK,-41,-89,82,90); VBlock(LTGRAY,-38,-86,76,83);
  VBlock(WHITE,-38,-85,68,77); VBlock(DKGRAY,31,-84,7,80);
  VBlock(BLUE,-35,-82,63,14); VBlock(LTCYAN,-32,-79,21,6);
  VBlock(WHITE,11,-80,8,9); VBlock(RED,21,-80,5,8);
  VBlock(DKGRAY,-29,-49,51,19); VBlock(DKGRAY,-22,-57,37,35);
  VBlock(DKGRAY,-16,-63,25,47); VBlock(BLACK,-23,-52,40,26);
  VBlock(BLACK,-16,-59,26,40); VBlock(BLUE,-17,-53,28,28);
  VBlock(LTBLUE,-19,-40,32,10); VBlock(LTCYAN,-16,-39,24,6);
  VBlock(WHITE,-15,-51,5,9);
  for (i=0;i<3;i++) {
    u=ToI64(10*Cos(vaClock*8+i*2.1));
    v=ToI64(10*Sin(vaClock*8+i*2.1));
    VBlock(LTPURPLE,u-7,v-42,7,6);
    u=31+i*8; v=ToI64(vaClock*29+18*i)%56;
    VBlock(LTCYAN,u,-10-v,8,8); VBlock(WHITE,u+1,-10-v,4,4);
  }
  VBlock(WHITE,-43,-8,14,6); VBlock(WHITE,23,-7,16,5);
}

U0 VTires(I64 x,I64 y,F64 q)
{
  I64 i,j;
  voSize=q*1.39; voY=y; voX=x;
  VPanel(BLACK,-6,10,48,59);
  for (i=0;i<3;i++) {
    voX=x+ToI64(voSize*(8-i*8+3*Sin(vaClock*4+i)));
    voY=y-ToI64(i*21*voSize);
    VPanel(BLACK,-20,21,41,39); VPanel(LTGRAY,-25,7,28,40);
    VPanel(DKGRAY,-24,5,26,37); VPanel(BLACK,-23,4,20,25);
    VBlock(DKGRAY,-39,-17,77,12);
    for (j=-35;j<36;j+=12) {
      VBlock(BLACK,j,-17,4,6); VBlock(BLACK,j+3,-11,4,6);
      VBlock(LTGRAY,j-2,-17,2,6);
    }
    VBlock(LTRED,-36,-4,72,2);
    VBlock(YELLOW,-36,-4,19,1);
  }
}

// No row buffer or fixed length. Hash the row number and run seed.
// Both the renderer and the collision check ask the same functions.
I64 VSeed(I64 i)
{
  I64 v=(i*1697+vaSeed*191+107)%65521;
  v=(v*v+vaSeed*193+167)%65521;
  return (v*v+9973*i)%65521;
}

I64 VTarget(I64 i)
{
  U8 *start="1221012";
  if (i<7) return start[i]-49;
  return VSeed(i)%3-1;
}

I64 VPatrol(I64 i)
{
  I64 k=1;
  if (i<7) {
    if (i==1 || i==3 || i==6) k=2;
  } else k=1+(VSeed(i)/13)%2;
  return (VTarget(i)+1+k)%3-1;
}

// 1 patrol, 2 girlfriend, 3 roadwork, 4 washer, 5 tires.
I64 VHazard(I64 i)
{
  U8 *intro="1234251",*mix="12132415213";
  if (i<7) return intro[i]-48;
  return mix[(VSeed(i)/37)%11]-48;
}

I64 VSecond(I64 i)
{
  I64 h=VHazard(i),k;
  if (i<4 || (i<14 && i%2)) return 0;
  if (i>=14 && VSeed(i)%7<2) return 0;
  k=1+(VSeed(i)/9)%4;
  if (k>=h) k++;
  return k;
}

I64 VStyle(I64 i)
{
  if (i==1) return vaSeed%3;
  if (i==4) return (vaSeed+1)%3;
  return (VSeed(i)/83)%3;
}

U0 VObject(I64 x,I64 y,F64 q,I64 kind,I64 i)
{
  if (kind==1) VCop(x,y,q);
  if (kind==2) VDate(x,y,q,VStyle(i));
  if (kind==3) VWorks(x,y,q);
  if (kind==4) VWash(x,y,q);
  if (kind==5) VTires(x,y,q);
}

U0 VTraffic()
{
  F64 z,q;
  I64 i,x,y,k,l,second;
  for (i=vaRow+4;i>=vaRow;i--) {
    z=i+1.0-vaDist;
    if (z>=0.0) {
      q=1.0/(1.0+1.95*z);
      x=VRoadX(q); y=159+ToI64(231*q);
      k=VPatrol(i); l=VTarget(i);
      VObject(x+ToI64(q*182*k),y,q,VHazard(i),i);
      second=VSecond(i);
      if (second) VObject(x-ToI64(q*182*(k+l)),y,q,second,i);
      VFloppy(x+ToI64(q*182*l),y,q);
    }
  }
}

I64 VCall()
{
  return VHazard(vaRow)==2 || VSecond(vaRow)==2;
}

U8 *VChore(I64 i)
{
  I64 k=(VSeed(i)/7)%12;
  if (i==1) k=0;
  if (i==4) k=1;
  if (!k) return "DO THE DISHES";
  if (k==1) return "TAKE OUT THE TRASH";
  if (k==2) return "FIX THE WIFI";
  if (k==3) return "FOLD THE LAUNDRY";
  if (k==4) return "WALK MY DOG";
  if (k==5) return "MOW THE LAWN";
  if (k==6) return "SCRUB THE TUB";
  if (k==7) return "VACUUM THE STAIRS";
  if (k==8) return "PICK UP YOUR SOCKS";
  if (k==9) return "CLEAN THE LITTER BOX";
  if (k==10) return "HANG THE SHELVES";
  return "WASH MY CAR";
}

// The incoming call lives above the horizon. The matching character
// stays in the road. Neither hides the lane that holds the disk.
U0 VCaller()
{
  I64 style=VStyle(vaRow),x=12,c=LTPURPLE,w;
  U8 *s=VChore(vaRow);
  w=12*StrLen(s);
  if (w<168) w=168;
  if (Sin((vaRow+0.5)*0.51+0.47)<0) x=628-96-w;
  if (ToI64(vaClock*6)%2) c=LTRED;
  VRect(BLACK,x-2,48,100+w,63);
  VRect(c,x,50,96+w,59);
  VRect(BLACK,x+2,52,92+w,55);
  VRect(PURPLE,x+4,54,60,51); VRect(LTPURPLE,x+64,52,2,55);
  voX=x+34; voY=99; voSize=1.76;
  VPortrait(style);
  voX=x+81; voY=62; voSize=0.93; VHeart(0,0,c);
  if (style==0) VText(WHITE,x+94,60,"LOLA  /  GIRLFRIEND");
  if (style==1) VText(WHITE,x+94,60,"RUBY  /  GIRLFRIEND");
  if (style==2) VText(WHITE,x+94,60,"TESS  /  GIRLFRIEND");
  VType(s,x+76,82,2,2,YELLOW,0);
  VRect(YELLOW,x+79+12*StrLen(s),82,3,9);
  VRect(YELLOW,x+79+12*StrLen(s),93,3,3);
}

U0 VMusic()
{
  U8 *riff="0<7?037:0<7?037:5A<87<:=5A<87037";
  I64 beat=ToI64(vaClock*8),n=0,k=ToI64(vaFx*12);
  if (!vaMute && vaMode!=2) {
    if (vaMode==4) {
      if (k<16) n=48-k*2;
    } else if (vaMode==1 && vaFlash==4 && k<7) {
      n=55+4*k;
    } else if (vaMode==1 && vaFlash==1 && vaFx<0.25) {
      n=58+k*4;
    } else if (vaMode==1 && vaFlash==2 && vaFx<0.4) {
      if (vaKind==2) n=60-(k%3)*5;
      else n=39-k*5;
    } else if (vaMode==1 && VCall && vaFx>0.3 && vaFx<0.68) {
      if (k%3) n=63+7*(k%2);
    } else {
      n=riff[beat%32]-48+30;
      if (beat%8==7) n+=12;
      if (vaClock*8-beat>0.79) n=0;
    }
  }
  if (n!=vaSound) {
    if (n) Snd(n); else Snd;
    vaSound=n;
  }
}

U0 VJob()
{
  vaMode=1; vaAim=0; vaX=0; vaDist=0; vaRow=0;
  vaDents=0; vaDisks=0; vaFlash=0; vaFx=1; vaHit=0;
  vaCombo=0; vaScore=0; vaBonus=0; vaSave=0; vaKind=0; vaPB=0;
  vaRuns++;
  vaSeed=(ToI64(vaClock*1000)+vaRuns*107)%65521;
  vaLast=tS;
}

U0 VResolve()
{
  I64 lane=0,target=VTarget(vaRow),patrol=VPatrol(vaRow);
  if (vaX>=0.5) lane=1;
  if (vaX<=-0.5) lane=-1;
  vaKind=0; vaSave=0; vaFx=0;
  if (lane==target) {
    vaDisks++; vaCombo++; vaBonus+=100; vaFlash=1;
    if (vaCombo==6) {
      vaCombo=0; vaFlash=4;
      if (vaDents>0) { vaDents--; vaSave=1; }
      else vaBonus+=600;
    }
  } else {
    vaCombo=0;
    if (lane==patrol) vaKind=VHazard(vaRow);
    else vaKind=VSecond(vaRow);
    if (vaKind) {
      vaDents++; vaFlash=2; vaHit=0.43;
      if (vaDents>=3) vaMode=4;
    } else vaFlash=3;
  }
  vaRow++;
}

U0 VStep()
{
  F64 now=tS,dt=now-vaLast,d;
  vaLast=now;
  if (dt<0) dt=0;
  if (dt>0.075) dt=0.075;
  if (vaMode==2) return;
  vaClock+=dt; vaFx+=dt;
  if (vaMode!=1) return;
  // 50 metres per row. Maximum speed still permits a two-lane switch.
  vaSpeed=0.55+vaDist*0.013;
  if (vaSpeed>1.18) vaSpeed=1.18;
  d=dt*5.5;
  if (vaAim-vaX>d) vaX+=d;
  else if (vaX-vaAim>d) vaX-=d;
  else vaX=vaAim;
  vaDist+=dt*vaSpeed;
  if (vaHit>0) vaHit-=dt;
  if (vaDist>=vaRow+0.963) VResolve;
  vaScore=ToI64(vaDist*50)+vaBonus;
  if (vaScore>vaBest) {vaBest=vaScore; vaPB=1;}
}

U8 *VImpact()
{
  if (vaKind==1) return "COP STOP  /  LICENSE AND FLOPPIES";
  if (vaKind==2) return "CAUGHT  /  YOU OWE HER A CHORE";
  if (vaKind==3) return "ROADWORK  /  SPEED BUMP FOUND";
  if (vaKind==4) return "WASHER  /  SPIN CYCLE";
  return "TIRE PILE  /  NO REFUNDS";
}

U0 VReport()
{
  I64 c=YELLOW;
  U8 *quip="MISSED DISK  /  STREAK RESET";
  if (vaFlash==4) {
    if (vaSave) quip="SIX IN A ROW  /  STRIKE REMOVED";
    else quip="SIX IN A ROW  /  600 BONUS";
  } else if (vaFlash==1) {
    c=LTCYAN;
    quip="+100  /  DISK SNATCHED";
    if (vaCombo==5) quip="+100  /  ONE MORE FOR A BONUS";
  } else if (vaFlash==2) {
    c=LTRED;
    quip=VImpact;
  }
  VRect(BLACK,160,408,320,23);
  VRect(c,160,408,3,23); VRect(c,477,408,3,23);
  VCenter(c,415,quip);
}

U0 VNum(I64 value,I64 x,I64 y,I64 c)
{
  U8 digits[32];
  StrPrint(digits,"%d",value);
  VType(digits,x-12*StrLen(digits),y,2,2,c,0);
}

U0 VHUD()
{
  I64 i,x,c;
  VRect(BLACK,0,0,640,39); VRect(LTPURPLE,0,39,640,2);
  VType("DISKS",12,12,2,2,LTCYAN,0);
  VNum(vaDisks,135,12,WHITE);
  for (i=0;i<6;i++) {
    x=147+i*15;
    if (i<vaCombo || (vaFlash==4 && vaFx<0.45)) c=YELLOW; else c=DKGRAY;
    VRect(c,x,13,12,13); VRect(BLACK,x+3,13,7,5);
    VRect(c,x+7,14,2,3); VRect(BLACK,x+2,20,8,5);
  }
  VType("SCORE",263,12,2,2,YELLOW,0);
  VNum(vaScore,430,12,WHITE);
  VType("STRIKES",458,12,2,2,LTRED,0);
  for (i=0;i<3;i++) {
    x=547+26*i;
    if (i<vaDents) c=LTRED; else c=DKGRAY;
    VQuad(c,x+5,10,x+24,10,x+19,28,x,28);
    if (i<vaDents) {
      VLine(BLACK,x+8,14,x+16,24);
      VLine(BLACK,x+16,14,x+8,24);
    }
  }
  if (vaMode==1 && VCall) VCaller;
  if (vaFx<0.64 && vaMode==1 && vaFlash) VReport;
  VRect(BLACK,0,441,640,39); VRect(LTCYAN,0,440,640,2);
  vaDC->color=YELLOW;
  GrPrint(vaDC,14,451,"%d MPH",ToI64(vaSpeed*112));
  for (i=0;i<16;i++) {
    if (i<ToI64(vaSpeed*13.6)) c=LTCYAN; else c=DKGRAY;
    if (i>=12 && c==LTCYAN) c=LTRED;
    VRect(c,14+i*7,464,5,5);
  }
  vaDC->color=WHITE;
  GrPrint(vaDC,149,451,"%d M   /   BEST %d",ToI64(vaDist*50),vaBest);
  VText(LTGRAY,149,465,"A/D  STEER     P  PAUSE     M  SOUND");
  if (vaMute) VText(LTGRAY,514,457,"RADIO OFF");
  else {
    VText(LTPURPLE,505,451,"64.0  KHZ");
    VText(WHITE,505,465,"HOLY C RADIO");
  }
}

U0 VBanner()
{
  I64 c=LTCYAN;
  U8 line[64];
  if (vaMode==4) c=LTRED;
  VQuad(PURPLE,70,137,594,137,570,304,46,304);
  VQuad(c,65,132,589,132,565,299,41,299);
  VQuad(BLACK,68,135,585,135,562,296,45,296);
  if (vaMode==2) {
    VCenter(c,149,"F L O P P Y   B E A C H   /   E N D L E S S");
    VType("PAUSED",213,174,6,5,-2,1);
    VCenter(WHITE,230,"Six disks in a row erase a strike or earn 600 bonus points.");
    VCenter(c,268,"[ P ]   RESUME");
  } else {
    if (vaPB) VCenter(YELLOW,149,"N E W   B E S T");
    else VCenter(c,149,"T H R E E   S T R I K E S");
    if (vaKind==1) VType("BUSTED",211,169,6,5,-1,1);
    else if (vaKind==2) VType("CHORE DUTY",170,169,5,5,-1,1);
    else VType("WIPED OUT",185,169,5,5,-1,1);
    if (vaKind==2) VCenter(WHITE,219,"She took the keys. You're on dishes until further notice.");
    else VCenter(WHITE,219,VImpact);
    StrPrint(line,"%d METRES    %d DISKS    SCORE %d    BEST %d",ToI64(vaDist*50),vaDisks,vaScore,vaBest);
    VCenter(YELLOW,243,line);
    VCenter(c,271,"[ SPACE ]   RETRY      [ T ]   TITLE");
  }
}

U0 VDraw(CTask *t,CDC *dc)
{
  I64 x,y;
  F64 a,d;
  vaDC=dc;
  VStep;
  VMusic;
  if (vaMode==0) { VCover; return; }
  VBeach;
  VTraffic;
  vaLX=0.56*Sin(vaDist*2); vaLY=0.80; vaLZ=-0.42;
  d=Sqrt(vaLX*vaLX+vaLY*vaLY+vaLZ*vaLZ);
  vaLX/=d; vaLY/=d; vaLZ/=d;
  x=320+ToI64(142*vaX);
  y=370+ToI64(2.0*Sin(vaDist*23));
  a=(vaAim-vaX)*0.28-vaX*0.13+0.00065*vaBend;
  if (vaHit>0 && vaMode==1 && vaKind!=2) {
    a+=0.26*Sin(vaFx*24);
    y-=ToI64(8*Sin(vaFx*35));
    VRect(RED,0,42,4,398); VRect(RED,636,42,4,398);
  }
  VCar(x,y,1.26,a,0.31,vaDist*18);
  VHUD;
  if (vaMode>=2) VBanner;
}

vaLast=tS;
Fs->draw_it=&VDraw;
while (vaKey!=CH_ESC && vaKey!=CH_SHIFT_ESC) {
  vaKey=GetKey(&vaScan);
  vaScan=vaScan&127;
  if (vaKey=='m' || vaKey=='M') vaMute=!vaMute;
  if ((vaKey=='p' || vaKey=='P') && (vaMode==1 || vaMode==2)) {
    vaMode=3-vaMode;
    vaLast=tS;
  }
  if (vaKey=='t' || vaKey=='T') { vaMode=0; vaFlash=0; }
  if (vaKey==CH_SPACE && (vaMode==0 || vaMode>=3)) VJob;
  if (vaMode==1) {
    if ((vaKey=='a' || vaKey=='A' || vaScan==SC_CURSOR_LEFT) && vaAim>-1) vaAim--;
    if ((vaKey=='d' || vaKey=='D' || vaScan==SC_CURSOR_RIGHT) && vaAim<1) vaAim++;
  }
}
Fs->draw_it=NULL;
Snd;
DCFill(gr.dc,TRANSPARENT);
Clear;
