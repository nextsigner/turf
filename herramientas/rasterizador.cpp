#include <cmath>
#include <vector>
#include <algorithm>
#include <cstring>
using namespace std;
struct V3{float x,y,z;};
static V3 operator+(V3 a,V3 b){return{a.x+b.x,a.y+b.y,a.z+b.z};} static V3 operator-(V3 a,V3 b){return{a.x-b.x,a.y-b.y,a.z-b.z};}
static V3 operator*(V3 a,float s){return{a.x*s,a.y*s,a.z*s};} static V3 mul(V3 a,V3 b){return{a.x*b.x,a.y*b.y,a.z*b.z};}
static float dot(V3 a,V3 b){return a.x*b.x+a.y*b.y+a.z*b.z;} static V3 nrm(V3 a){return a*(1/max(1e-9f,sqrtf(dot(a,a))));} static float cl(float v){return v<0?0:v>1?1:v;}
struct Tex{int n;vector<vector<float>> m;vector<int>w,h;
 void mk(const float*d,int W,int H){m.clear();w.clear();h.clear();m.emplace_back(d,d+W*H*4);w.push_back(W);h.push_back(H);while(W>1||H>1){int a=max(1,W/2),b=max(1,H/2);vector<float>&p=m.back();vector<float>q(a*b*4);for(int y=0;y<b;y++)for(int x=0;x<a;x++)for(int c=0;c<4;c++)q[(y*a+x)*4+c]=.25f*(p[((min(2*y,H-1))*W+min(2*x,W-1))*4+c]+p[(min(2*y+1,H-1)*W+min(2*x,W-1))*4+c]+p[(min(2*y,H-1)*W+min(2*x+1,W-1))*4+c]+p[(min(2*y+1,H-1)*W+min(2*x+1,W-1))*4+c]);m.push_back(q);W=a;H=b;w.push_back(W);h.push_back(H);}n=m.size();}
 void lv(int l,float u,float v,float*o){int W=w[l],H=h[l];float x=(u-floorf(u))*W-.5f,y=(1-(v-floorf(v)))*H-.5f;int x0=floorf(x),y0=floorf(y);float fx=x-x0,fy=y-y0;auto X=[&](int a){return((a%W)+W)%W;};auto Y=[&](int a){return((a%H)+H)%H;};for(int c=0;c<4;c++){float*p=m[l].data();o[c]=(p[(Y(y0)*W+X(x0))*4+c]*(1-fx)+p[(Y(y0)*W+X(x0+1))*4+c]*fx)*(1-fy)+(p[(Y(y0+1)*W+X(x0))*4+c]*(1-fx)+p[(Y(y0+1)*W+X(x0+1))*4+c]*fx)*fy;}}
 void s(float u,float v,float l,float*o){l=max(0.f,min(l,(float)n-1));int a=l;float b[4];lv(a,u,v,o);if(a+1<n){lv(a+1,u,v,b);for(int c=0;c<4;c++)o[c]+=(b[c]-o[c])*(l-a);}}};
static vector<Tex> T;
extern "C"{
int tex(const float*d,int W,int H){T.emplace_back();T.back().mk(d,W,H);return T.size()-1;}
// L: 2 luces (dir hacia la luz, color) + ambiente ; mat: base3, rough, spec, unlit, modo(0 op,1 mask,2 blend,3 screen), cutoff, envtex, envk, roughtex, roughscale
void dib(float*img,float*Z,int W,int H,const float*cam,float f,const float*P,const float*N,const float*U,const float*C,const int*F,int nf,int t,const float*L,const float*fog,const float*M,float ul){
 V3 c0{cam[0],cam[1],cam[2]},r{cam[3],cam[4],cam[5]},u{cam[6],cam[7],cam[8]},d{cam[9],cam[10],cam[11]};
 for(int k=0;k<nf;k++){struct Q{float x,y,z;V3 p,n;float a[6];}v[4],o[5];int m=0;Q in[3];
  for(int i=0;i<3;i++){int j=F[3*k+i];V3 p{P[3*j],P[3*j+1],P[3*j+2]},e=p-c0;in[i].x=dot(e,r);in[i].y=dot(e,u);in[i].z=dot(e,d);in[i].p=p;in[i].n={N[3*j],N[3*j+1],N[3*j+2]};in[i].a[0]=U[2*j];in[i].a[1]=U[2*j+1];for(int q=0;q<4;q++)in[i].a[2+q]=C[4*j+q];}
  const float nz=5;for(int i=0;i<3;i++){Q&A=in[i],&B=in[(i+1)%3];if(A.z>=nz)v[m++]=A;if((A.z>=nz)!=(B.z>=nz)){float s=(nz-A.z)/(B.z-A.z);Q R;R.x=A.x+(B.x-A.x)*s;R.y=A.y+(B.y-A.y)*s;R.z=nz;R.p=A.p+(B.p-A.p)*s;R.n=A.n+(B.n-A.n)*s;for(int q=0;q<6;q++)R.a[q]=A.a[q]+(B.a[q]-A.a[q])*s;v[m++]=R;}}
  for(int g=1;g+1<m;g++){Q*A=&v[0],*B=&v[g],*D=&v[g+1];float X[3],Y[3],I[3];Q*q3[3]={A,B,D};for(int i=0;i<3;i++){I[i]=1/q3[i]->z;X[i]=W/2.f+q3[i]->x*I[i]*f;Y[i]=H/2.f-q3[i]->y*I[i]*f;}
   float den=(Y[1]-Y[2])*(X[0]-X[2])+(X[2]-X[1])*(Y[0]-Y[2]);if(fabsf(den)<1e-7)continue;float fac=den<0?1:-1; // y hacia abajo: antihorario = den<0
   // lod por area
   float au=fabsf((B->a[0]-A->a[0])*(D->a[1]-A->a[1])-(D->a[0]-A->a[0])*(B->a[1]-A->a[1]));
   int x0=max(0.f,floorf(min({X[0],X[1],X[2]}))),x1=min(W-1.f,ceilf(max({X[0],X[1],X[2]}))),y0=max(0.f,floorf(min({Y[0],Y[1],Y[2]}))),y1=min(H-1.f,ceilf(max({Y[0],Y[1],Y[2]})));
   V3 ge=B->p-A->p,gf=D->p-A->p;V3 gn{ge.y*gf.z-ge.z*gf.y,ge.z*gf.x-ge.x*gf.z,ge.x*gf.y-ge.y*gf.x};float ar=sqrtf(dot(gn,gn));float dens=ar>0?sqrtf(au/ar):0;gn=nrm(gn);
   for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f;float a=((Y[1]-Y[2])*(px-X[2])+(X[2]-X[1])*(py-Y[2]))/den,b=((Y[2]-Y[0])*(px-X[2])+(X[0]-X[2])*(py-Y[2]))/den,c=1-a-b;if(a<0||b<0||c<0)continue;
    float iz=a*I[0]+b*I[1]+c*I[2];float&zz=Z[y*W+x];if(iz<=zz)continue;float w0=a*I[0]/iz,w1=b*I[1]/iz,w2=c*I[2]/iz;float q[6];for(int i=0;i<6;i++)q[i]=A->a[i]*w0+B->a[i]*w1+D->a[i]*w2;
    V3 p=A->p*w0+B->p*w1+D->p*w2,n=nrm(A->n*w0+B->n*w1+D->n*w2)*fac;V3 V=nrm(c0-p);float dist=1/iz;float tc[4]={1,1,1,1};
    float ct=max(.12f,fabsf(dot(gn,V)));float lod=0;if(t>=0){lod=log2f(max(1e-6f,dens*T[t].w[0]*dist/f/sqrtf(ct)));T[t].s(q[0],q[1],lod,tc);}
    float alfa=tc[3]*q[5];int modo=M[6];if(modo==1&&alfa<M[7])continue;V3 col{tc[0]*q[2]*M[0],tc[1]*q[3]*M[1],tc[2]*q[4]*M[2]};V3 out;
    if(M[5]>.5)out=col;else{V3 dif=mul(col,{L[12],L[13],L[14]}),sp{0,0,0};float ro=M[3];if(M[10]>=0){float rr[4];T[(int)M[10]].s(q[0]*M[11],q[1]*M[11],lod-1,rr);ro=rr[1];}
      for(int i=0;i<2;i++){V3 l{L[6*i],L[6*i+1],L[6*i+2]},lc{L[6*i+3],L[6*i+4],L[6*i+5]};float nl=cl(dot(n,l));dif=dif+mul(col,lc)*nl;V3 hh=nrm(V+l);float nh=cl(dot(n,hh)),a2=max(.0004f,ro*ro*ro*ro),D_=a2/(powf(nh*nh*(a2-1)+1,2));sp=sp+lc*(min(D_/12.6f,8.f)*.04f*nl*M[4]);}
      if(M[8]>=0){V3 R=n*(2*dot(n,V))-V;float nv=cl(dot(n,V));float F=.04f+(max(1-ro,.04f)-.04f)*powf(1-nv,5);float e[4];T[(int)M[8]].s(atan2f(R.z,R.x)/6.28318f+.5f,asinf(max(-1.f,min(1.f,R.y)))/3.14159f+.5f,ro*6.5f,e);sp=sp+V3{e[0],e[1],e[2]}*(F*M[9]);}
      out=dif+sp;float s=cl((dist-fog[0])/(fog[1]-fog[0]));s=powf(s*s*(3-2*s),fog[2])*fog[3];out=out*(1-s)+V3{fog[4],fog[5],fog[6]}*s;}
    float*g=img+3*(y*W+x);V3 tm{1-expf(-out.x),1-expf(-out.y),1-expf(-out.z)};
    if(modo==2){g[0]+=(tm.x-g[0])*alfa;g[1]+=(tm.y-g[1])*alfa;g[2]+=(tm.z-g[2])*alfa;}else if(modo==3){g[0]+=tm.x*(1-g[0]);g[1]+=tm.y*(1-g[1]);g[2]+=tm.z*(1-g[2]);}else{zz=iz;g[0]=tm.x;g[1]=tm.y;g[2]=tm.z;}}}}}
}
