// TempleBox | A real-time HolyC drawing callback in 16 colors.
// The mouse changes the viewing angle. Hold the left button for a tone.
I64 tb_x[8],tb_y[8],tb_z[8],tb_color=0;

U0 TBEdge(CDC *dc,I64 a,I64 b,I64 col)
{
  dc->color=col;
  GrLine(dc,tb_x[a],tb_y[a],tb_x[b],tb_y[b]);
  GrLine(dc,tb_x[a]+1,tb_y[a],tb_x[b]+1,tb_y[b]);
  GrLine(dc,tb_x[a],tb_y[a]+1,tb_x[b],tb_y[b]+1);
}

U0 TBCube(CDC *dc,F64 yaw,F64 pitch,I64 r,I64 cy,I64 light,I64 shade)
{
  I64 i,j,k,col;
  F64 x,y,z,u,v,w,m,ca=Cos(yaw),sa=Sin(yaw),cb=Cos(pitch),sb=Sin(pitch);
  for(i=0;i<8;i++) {
    x=((i&1)*2-1)*r;
    y=((i&2)-1)*r;
    z=((i&4)/2-1)*r;
    u=ca*x-sa*z;
    v=sa*x+ca*z;
    w=cb*v+sb*y;
    m=500.0/(500.0+w);
    tb_x[i]=320+u*m;
    tb_y[i]=cy+(cb*y-sb*v)*m;
    tb_z[i]=w;
  }
  for(k=0;k<2;k++)
    for(i=0;i<8;i++)
      for(j=1;j<=4;j*=2)
        if(!(i&j)) {
          col=shade;
          if(tb_z[i]+tb_z[i+j]<r/2) col=light;
          if((k==0 && col==shade)||(k==1 && col==light))
            TBEdge(dc,i,i+j,col);
        }
  for(i=0;i<8;i++) {
    dc->color=light;
    GrRect(dc,tb_x[i]-2,tb_y[i]-2,6,6);
    dc->color=WHITE;
    GrRect(dc,tb_x[i]-1,tb_y[i]-1,4,4);
  }
}

U0 TBPaint(CTask *t,CDC *dc)
{
  I64 i,x,y,cy,n,ink=LTCYAN;
  F64 a=tS;
  if(tb_color==1) ink=LTPURPLE;
  if(tb_color==2) ink=LTGREEN;
  dc->color=BLACK;
  GrRect(dc,0,0,640,480);
  for(i=1;i<135;i++) {
    x=(i*197+i*i*17)%631+4;
    y=(i*71+i*i*13)%293+42;
    dc->color=DKGRAY;
    if(i%5==0) dc->color=LTBLUE;
    if(i%11==0) {
      dc->color=WHITE;
      GrRect(dc,x-2,y,5,1);
      GrRect(dc,x,y-2,1,5);
    } else GrPlot(dc,x,y);
  }
  dc->color=BLUE;
  for(i=-16;i<=16;i++)
    GrLine(dc,320+18*i,340,320+79*i,443);
  for(i=0;i<11;i++) {
    y=340+i*i;
    GrLine(dc,0,y,639,y);
  }
  dc->color=LTBLUE;
  GrLine(dc,0,340,639,340);
  cy=205+Sin(a*1.75)*10;
  TBCube(dc,-a*0.86,0.52,28,cy,YELLOW,LTRED);
  TBCube(dc,a*0.60+ms.pos.x*0.006,0.44+ms.pos.y*0.004,92,cy,ink,LTBLUE);
  dc->color=BLUE;
  GrRect(dc,0,0,640,32);
  GrRect(dc,0,448,640,32);
  dc->color=ink;
  GrRect(dc,16,9,14,14);
  dc->color=BLUE;
  GrRect(dc,19,12,8,8);
  dc->color=WHITE;
  GrPrint(dc,42,12,"TEMPLEBOX");
  GrPrint(dc,444,12,"HolyC   /   640 x 480");
  GrPrint(dc,16,460,"Mouse: rotate");
  GrPrint(dc,166,460,"Hold left: sound");
  GrPrint(dc,340,460,"Space: color");
  GrPrint(dc,538,460,"Esc: exit");
  n=ms.pos.x/20;
  if(ms.lb) Snd(42+n);
  else Snd;
  for(i=0;i<32;i++) {
    dc->color=LTBLUE;
    if(ms.lb && i<=n) dc->color=ink;
    GrRect(dc,226+i*6,13,4,6);
  }
}
Fs->draw_it=&TBPaint;
I64 tb_key=0;
while(tb_key!=CH_ESC && tb_key!=CH_SHIFT_ESC) {
  tb_key=GetKey;
  if(tb_key==CH_SPACE) tb_color=(tb_color+1)%3;
}
Fs->draw_it=NULL;
Snd;
DCFill(gr.dc,TRANSPARENT);
Clear;
