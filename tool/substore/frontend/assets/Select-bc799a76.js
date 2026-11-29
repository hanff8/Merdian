import{d as Ne,U as h,bc as xt,bd as Ct,aW as Je,at as Qe,j as a,be as Ot,bf as Ft,e as re,f as m,ab as R,al as Ke,g as te,l as Te,a8 as ne,bg as Tt,h as z,bh as Oe,a4 as Fe,ao as St,bi as Rt,m as He,n as Xe,bj as Mt,bk as _t,Z as je,ay as Pt,F as It,aR as Bt,k as zt,bl as At,a7 as qe,aP as $t,bm as kt,an as Et,bn as Dt,bo as Le,bp as Wt,a6 as Vt,bq as jt,as as Ue,br as Lt,bs as Ut,bt as Nt,T as Kt,bu as Ht,bv as qt,bw as Ye,bx as Yt,by as Zt,aE as Ze,bz as Gt,bA as Jt,aa as U}from"./index-50a5a846.js";function Qt(e){switch(typeof e){case"string":return e||void 0;case"number":return String(e);default:return}}const G="v-hidden",Xt=Ft("[v-hidden]",{display:"none!important"}),Ge=Ne({name:"Overflow",props:{getCounter:Function,getTail:Function,updateCounter:Function,onUpdateOverflow:Function},setup(e,{slots:F}){const O=h(null),v=h(null);function b(){const{value:P}=O,{getCounter:i,getTail:I}=e;let f;if(i!==void 0?f=i():f=v.value,!P||!f)return;f.hasAttribute(G)&&f.removeAttribute(G);const{children:T}=P,B=P.offsetWidth,_=[],S=F.tail?I==null?void 0:I():null;let g=S?S.offsetWidth:0,y=!1;const k=P.children.length-(F.tail?1:0);for(let w=0;w<k-1;++w){if(w<0)continue;const D=T[w];if(y){D.hasAttribute(G)||D.setAttribute(G,"");continue}else D.hasAttribute(G)&&D.removeAttribute(G);const V=D.offsetWidth;if(g+=V,_[w]=V,g>B){const{updateCounter:W}=e;for(let C=w;C>=0;--C){const A=k-1-C;W!==void 0?W(A):f.textContent=`${A}`;const j=f.offsetWidth;if(g-=_[C],g+j<=B||C===0){y=!0,w=C-1,S&&(w===-1?(S.style.maxWidth=`${B-j}px`,S.style.boxSizing="border-box"):S.style.maxWidth="");break}}}}const{onUpdateOverflow:x}=e;y?x!==void 0&&x(!0):(x!==void 0&&x(!1),f.setAttribute(G,""))}const E=xt();return Xt.mount({id:"vueuc/overflow",head:!0,anchorMetaName:Ct,ssr:E}),Je(b),{selfRef:O,counterRef:v,sync:b}},render(){const{$slots:e}=this;return Qe(this.sync),a("div",{class:"v-overflow",ref:"selfRef"},[Ot(e,"default"),e.counter?e.counter():a("span",{style:{display:"inline-block"},ref:"counterRef"}),e.tail?e.tail():null])}}),en=re([m("base-selection",`
 position: relative;
 z-index: auto;
 box-shadow: none;
 width: 100%;
 max-width: 100%;
 display: inline-block;
 vertical-align: bottom;
 border-radius: var(--n-border-radius);
 min-height: var(--n-height);
 line-height: 1.5;
 font-size: var(--n-font-size);
 `,[m("base-loading",`
 color: var(--n-loading-color);
 `),m("base-selection-tags","min-height: var(--n-height);"),R("border, state-border",`
 position: absolute;
 left: 0;
 right: 0;
 top: 0;
 bottom: 0;
 pointer-events: none;
 border: var(--n-border);
 border-radius: inherit;
 transition:
 box-shadow .3s var(--n-bezier),
 border-color .3s var(--n-bezier);
 `),R("state-border",`
 z-index: 1;
 border-color: #0000;
 `),m("base-suffix",`
 cursor: pointer;
 position: absolute;
 top: 50%;
 transform: translateY(-50%);
 right: 10px;
 `,[R("arrow",`
 font-size: var(--n-arrow-size);
 color: var(--n-arrow-color);
 transition: color .3s var(--n-bezier);
 `)]),m("base-selection-overlay",`
 display: flex;
 align-items: center;
 white-space: nowrap;
 pointer-events: none;
 position: absolute;
 top: 0;
 right: 0;
 bottom: 0;
 left: 0;
 padding: var(--n-padding-single);
 transition: color .3s var(--n-bezier);
 `,[R("wrapper",`
 flex-basis: 0;
 flex-grow: 1;
 overflow: hidden;
 text-overflow: ellipsis;
 `)]),m("base-selection-placeholder",`
 color: var(--n-placeholder-color);
 `,[R("inner",`
 max-width: 100%;
 overflow: hidden;
 `)]),m("base-selection-tags",`
 cursor: pointer;
 outline: none;
 box-sizing: border-box;
 position: relative;
 z-index: auto;
 display: flex;
 padding: var(--n-padding-multiple);
 flex-wrap: wrap;
 align-items: center;
 width: 100%;
 vertical-align: bottom;
 background-color: var(--n-color);
 border-radius: inherit;
 transition:
 color .3s var(--n-bezier),
 box-shadow .3s var(--n-bezier),
 background-color .3s var(--n-bezier);
 `),m("base-selection-label",`
 height: var(--n-height);
 display: inline-flex;
 width: 100%;
 vertical-align: bottom;
 cursor: pointer;
 outline: none;
 z-index: auto;
 box-sizing: border-box;
 position: relative;
 transition:
 color .3s var(--n-bezier),
 box-shadow .3s var(--n-bezier),
 background-color .3s var(--n-bezier);
 border-radius: inherit;
 background-color: var(--n-color);
 align-items: center;
 `,[m("base-selection-input",`
 font-size: inherit;
 line-height: inherit;
 outline: none;
 cursor: pointer;
 box-sizing: border-box;
 border:none;
 width: 100%;
 padding: var(--n-padding-single);
 background-color: #0000;
 color: var(--n-text-color);
 transition: color .3s var(--n-bezier);
 caret-color: var(--n-caret-color);
 `,[R("content",`
 text-overflow: ellipsis;
 overflow: hidden;
 white-space: nowrap; 
 `)]),R("render-label",`
 color: var(--n-text-color);
 `)]),Ke("disabled",[re("&:hover",[R("state-border",`
 box-shadow: var(--n-box-shadow-hover);
 border: var(--n-border-hover);
 `)]),te("focus",[R("state-border",`
 box-shadow: var(--n-box-shadow-focus);
 border: var(--n-border-focus);
 `)]),te("active",[R("state-border",`
 box-shadow: var(--n-box-shadow-active);
 border: var(--n-border-active);
 `),m("base-selection-label","background-color: var(--n-color-active);"),m("base-selection-tags","background-color: var(--n-color-active);")])]),te("disabled","cursor: not-allowed;",[R("arrow",`
 color: var(--n-arrow-color-disabled);
 `),m("base-selection-label",`
 cursor: not-allowed;
 background-color: var(--n-color-disabled);
 `,[m("base-selection-input",`
 cursor: not-allowed;
 color: var(--n-text-color-disabled);
 `),R("render-label",`
 color: var(--n-text-color-disabled);
 `)]),m("base-selection-tags",`
 cursor: not-allowed;
 background-color: var(--n-color-disabled);
 `),m("base-selection-placeholder",`
 cursor: not-allowed;
 color: var(--n-placeholder-color-disabled);
 `)]),m("base-selection-input-tag",`
 height: calc(var(--n-height) - 6px);
 line-height: calc(var(--n-height) - 6px);
 outline: none;
 display: none;
 position: relative;
 margin-bottom: 3px;
 max-width: 100%;
 vertical-align: bottom;
 `,[R("input",`
 font-size: inherit;
 font-family: inherit;
 min-width: 1px;
 padding: 0;
 background-color: #0000;
 outline: none;
 border: none;
 max-width: 100%;
 overflow: hidden;
 width: 1em;
 line-height: inherit;
 cursor: pointer;
 color: var(--n-text-color);
 caret-color: var(--n-caret-color);
 `),R("mirror",`
 position: absolute;
 left: 0;
 top: 0;
 white-space: pre;
 visibility: hidden;
 user-select: none;
 -webkit-user-select: none;
 opacity: 0;
 `)]),["warning","error"].map(e=>te(`${e}-status`,[R("state-border",`border: var(--n-border-${e});`),Ke("disabled",[re("&:hover",[R("state-border",`
 box-shadow: var(--n-box-shadow-hover-${e});
 border: var(--n-border-hover-${e});
 `)]),te("active",[R("state-border",`
 box-shadow: var(--n-box-shadow-active-${e});
 border: var(--n-border-active-${e});
 `),m("base-selection-label",`background-color: var(--n-color-active-${e});`),m("base-selection-tags",`background-color: var(--n-color-active-${e});`)]),te("focus",[R("state-border",`
 box-shadow: var(--n-box-shadow-focus-${e});
 border: var(--n-border-focus-${e});
 `)])])]))]),m("base-selection-popover",`
 margin-bottom: -3px;
 display: flex;
 flex-wrap: wrap;
 margin-right: -8px;
 `),m("base-selection-tag-wrapper",`
 max-width: 100%;
 display: inline-flex;
 padding: 0 7px 3px 0;
 `,[re("&:last-child","padding-right: 0;"),m("tag",`
 font-size: 14px;
 max-width: 100%;
 `,[R("content",`
 line-height: 1.25;
 text-overflow: ellipsis;
 overflow: hidden;
 `)])])]),tn=Ne({name:"InternalSelection",props:Object.assign(Object.assign({},Te.props),{clsPrefix:{type:String,required:!0},bordered:{type:Boolean,default:void 0},active:Boolean,pattern:{type:String,default:""},placeholder:String,selectedOption:{type:Object,default:null},selectedOptions:{type:Array,default:null},labelField:{type:String,default:"label"},valueField:{type:String,default:"value"},multiple:Boolean,filterable:Boolean,clearable:Boolean,disabled:Boolean,size:{type:String,default:"medium"},loading:Boolean,autofocus:Boolean,showArrow:{type:Boolean,default:!0},inputProps:Object,focused:Boolean,renderTag:Function,onKeydown:Function,onClick:Function,onBlur:Function,onFocus:Function,onDeleteOption:Function,maxTagCount:[String,Number],onClear:Function,onPatternInput:Function,onPatternFocus:Function,onPatternBlur:Function,renderLabel:Function,status:String,inlineThemeDisabled:Boolean,ignoreComposition:{type:Boolean,default:!0},onResize:Function}),setup(e){const F=h(null),O=h(null),v=h(null),b=h(null),E=h(null),P=h(null),i=h(null),I=h(null),f=h(null),T=h(null),B=h(!1),_=h(!1),S=h(!1),g=Te("InternalSelection","-internal-selection",en,Tt,e,ne(e,"clsPrefix")),y=z(()=>e.clearable&&!e.disabled&&(S.value||e.active)),k=z(()=>e.selectedOption?e.renderTag?e.renderTag({option:e.selectedOption,handleClose:()=>{}}):e.renderLabel?e.renderLabel(e.selectedOption,!0):Oe(e.selectedOption[e.labelField],e.selectedOption,!0):e.placeholder),x=z(()=>{const n=e.selectedOption;if(n)return n[e.labelField]}),w=z(()=>e.multiple?!!(Array.isArray(e.selectedOptions)&&e.selectedOptions.length):e.selectedOption!==null);function D(){var n;const{value:l}=F;if(l){const{value:p}=O;p&&(p.style.width=`${l.offsetWidth}px`,e.maxTagCount!=="responsive"&&((n=f.value)===null||n===void 0||n.sync()))}}function V(){const{value:n}=T;n&&(n.style.display="none")}function W(){const{value:n}=T;n&&(n.style.display="inline-block")}Fe(ne(e,"active"),n=>{n||V()}),Fe(ne(e,"pattern"),()=>{e.multiple&&Qe(D)});function C(n){const{onFocus:l}=e;l&&l(n)}function A(n){const{onBlur:l}=e;l&&l(n)}function j(n){const{onDeleteOption:l}=e;l&&l(n)}function oe(n){const{onClear:l}=e;l&&l(n)}function N(n){const{onPatternInput:l}=e;l&&l(n)}function J(n){var l;(!n.relatedTarget||!(!((l=v.value)===null||l===void 0)&&l.contains(n.relatedTarget)))&&C(n)}function $(n){var l;!((l=v.value)===null||l===void 0)&&l.contains(n.relatedTarget)||A(n)}function le(n){oe(n)}function se(){S.value=!0}function ue(){S.value=!1}function Q(n){!e.active||!e.filterable||n.target!==O.value&&n.preventDefault()}function de(n){j(n)}function X(n){if(n.key==="Backspace"&&!Y.value&&!e.pattern.length){const{selectedOptions:l}=e;l!=null&&l.length&&de(l[l.length-1])}}const Y=h(!1);let K=null;function ce(n){const{value:l}=F;if(l){const p=n.target.value;l.textContent=p,D()}e.ignoreComposition&&Y.value?K=n:N(n)}function Se(){Y.value=!0}function Re(){Y.value=!1,e.ignoreComposition&&N(K),K=null}function Me(n){var l;_.value=!0,(l=e.onPatternFocus)===null||l===void 0||l.call(e,n)}function _e(n){var l;_.value=!1,(l=e.onPatternBlur)===null||l===void 0||l.call(e,n)}function he(){var n,l;if(e.filterable)_.value=!1,(n=P.value)===null||n===void 0||n.blur(),(l=O.value)===null||l===void 0||l.blur();else if(e.multiple){const{value:p}=b;p==null||p.blur()}else{const{value:p}=E;p==null||p.blur()}}function fe(){var n,l,p;e.filterable?(_.value=!1,(n=P.value)===null||n===void 0||n.focus()):e.multiple?(l=b.value)===null||l===void 0||l.focus():(p=E.value)===null||p===void 0||p.focus()}function Z(){const{value:n}=O;n&&(W(),n.focus())}function L(){const{value:n}=O;n&&n.blur()}function ve(n){const{value:l}=i;l&&l.setTextContent(`+${n}`)}function ee(){const{value:n}=I;return n}function Pe(){return O.value}let ie=null;function ae(){ie!==null&&window.clearTimeout(ie)}function Ie(){e.disabled||e.active||(ae(),ie=window.setTimeout(()=>{w.value&&(B.value=!0)},100))}function Be(){ae()}function ze(n){n||(ae(),B.value=!1)}Fe(w,n=>{n||(B.value=!1)}),Je(()=>{St(()=>{const n=P.value;n&&(n.tabIndex=e.disabled||_.value?-1:0)})}),Rt(v,e.onResize);const{inlineThemeDisabled:be}=e,ge=z(()=>{const{size:n}=e,{common:{cubicBezierEaseInOut:l},self:{borderRadius:p,color:pe,placeholderColor:Ae,textColor:$e,paddingSingle:ke,paddingMultiple:Ee,caretColor:me,colorDisabled:we,textColorDisabled:ye,placeholderColorDisabled:De,colorActive:We,boxShadowFocus:xe,boxShadowActive:q,boxShadowHover:t,border:o,borderFocus:r,borderHover:c,borderActive:s,arrowColor:d,arrowColorDisabled:u,loadingColor:M,colorActiveWarning:Ce,boxShadowFocusWarning:Ve,boxShadowActiveWarning:et,boxShadowHoverWarning:tt,borderWarning:nt,borderFocusWarning:ot,borderHoverWarning:lt,borderActiveWarning:it,colorActiveError:at,boxShadowFocusError:rt,boxShadowActiveError:st,boxShadowHoverError:ut,borderError:dt,borderFocusError:ct,borderHoverError:ht,borderActiveError:ft,clearColor:vt,clearColorHover:bt,clearColorPressed:gt,clearSize:pt,arrowSize:mt,[He("height",n)]:wt,[He("fontSize",n)]:yt}}=g.value;return{"--n-bezier":l,"--n-border":o,"--n-border-active":s,"--n-border-focus":r,"--n-border-hover":c,"--n-border-radius":p,"--n-box-shadow-active":q,"--n-box-shadow-focus":xe,"--n-box-shadow-hover":t,"--n-caret-color":me,"--n-color":pe,"--n-color-active":We,"--n-color-disabled":we,"--n-font-size":yt,"--n-height":wt,"--n-padding-single":ke,"--n-padding-multiple":Ee,"--n-placeholder-color":Ae,"--n-placeholder-color-disabled":De,"--n-text-color":$e,"--n-text-color-disabled":ye,"--n-arrow-color":d,"--n-arrow-color-disabled":u,"--n-loading-color":M,"--n-color-active-warning":Ce,"--n-box-shadow-focus-warning":Ve,"--n-box-shadow-active-warning":et,"--n-box-shadow-hover-warning":tt,"--n-border-warning":nt,"--n-border-focus-warning":ot,"--n-border-hover-warning":lt,"--n-border-active-warning":it,"--n-color-active-error":at,"--n-box-shadow-focus-error":rt,"--n-box-shadow-active-error":st,"--n-box-shadow-hover-error":ut,"--n-border-error":dt,"--n-border-focus-error":ct,"--n-border-hover-error":ht,"--n-border-active-error":ft,"--n-clear-size":pt,"--n-clear-color":vt,"--n-clear-color-hover":bt,"--n-clear-color-pressed":gt,"--n-arrow-size":mt}}),H=be?Xe("internal-selection",z(()=>e.size[0]),ge,e):void 0;return{mergedTheme:g,mergedClearable:y,patternInputFocused:_,filterablePlaceholder:k,label:x,selected:w,showTagsPanel:B,isComposing:Y,counterRef:i,counterWrapperRef:I,patternInputMirrorRef:F,patternInputRef:O,selfRef:v,multipleElRef:b,singleElRef:E,patternInputWrapperRef:P,overflowRef:f,inputTagElRef:T,handleMouseDown:Q,handleFocusin:J,handleClear:le,handleMouseEnter:se,handleMouseLeave:ue,handleDeleteOption:de,handlePatternKeyDown:X,handlePatternInputInput:ce,handlePatternInputBlur:_e,handlePatternInputFocus:Me,handleMouseEnterCounter:Ie,handleMouseLeaveCounter:Be,handleFocusout:$,handleCompositionEnd:Re,handleCompositionStart:Se,onPopoverUpdateShow:ze,focus:fe,focusInput:Z,blur:he,blurInput:L,updateCounter:ve,getCounter:ee,getTail:Pe,renderLabel:e.renderLabel,cssVars:be?void 0:ge,themeClass:H==null?void 0:H.themeClass,onRender:H==null?void 0:H.onRender}},render(){const{status:e,multiple:F,size:O,disabled:v,filterable:b,maxTagCount:E,bordered:P,clsPrefix:i,onRender:I,renderTag:f,renderLabel:T}=this;I==null||I();const B=E==="responsive",_=typeof E=="number",S=B||_,g=a(_t,null,{default:()=>a(Mt,{clsPrefix:i,loading:this.loading,showArrow:this.showArrow,showClear:this.mergedClearable&&this.selected,onClear:this.handleClear},{default:()=>{var k,x;return(x=(k=this.$slots).arrow)===null||x===void 0?void 0:x.call(k)}})});let y;if(F){const{labelField:k}=this,x=$=>a("div",{class:`${i}-base-selection-tag-wrapper`,key:$.value},f?f({option:$,handleClose:()=>{this.handleDeleteOption($)}}):a(je,{size:O,closable:!$.disabled,disabled:v,onClose:()=>{this.handleDeleteOption($)},internalCloseIsButtonTag:!1,internalCloseFocusable:!1},{default:()=>T?T($,!0):Oe($[k],$,!0)})),w=()=>(_?this.selectedOptions.slice(0,E):this.selectedOptions).map(x),D=b?a("div",{class:`${i}-base-selection-input-tag`,ref:"inputTagElRef",key:"__input-tag__"},a("input",Object.assign({},this.inputProps,{ref:"patternInputRef",tabindex:-1,disabled:v,value:this.pattern,autofocus:this.autofocus,class:`${i}-base-selection-input-tag__input`,onBlur:this.handlePatternInputBlur,onFocus:this.handlePatternInputFocus,onKeydown:this.handlePatternKeyDown,onInput:this.handlePatternInputInput,onCompositionstart:this.handleCompositionStart,onCompositionend:this.handleCompositionEnd})),a("span",{ref:"patternInputMirrorRef",class:`${i}-base-selection-input-tag__mirror`},this.pattern)):null,V=B?()=>a("div",{class:`${i}-base-selection-tag-wrapper`,ref:"counterWrapperRef"},a(je,{size:O,ref:"counterRef",onMouseenter:this.handleMouseEnterCounter,onMouseleave:this.handleMouseLeaveCounter,disabled:v})):void 0;let W;if(_){const $=this.selectedOptions.length-E;$>0&&(W=a("div",{class:`${i}-base-selection-tag-wrapper`,key:"__counter__"},a(je,{size:O,ref:"counterRef",onMouseenter:this.handleMouseEnterCounter,disabled:v},{default:()=>`+${$}`})))}const C=B?b?a(Ge,{ref:"overflowRef",updateCounter:this.updateCounter,getCounter:this.getCounter,getTail:this.getTail,style:{width:"100%",display:"flex",overflow:"hidden"}},{default:w,counter:V,tail:()=>D}):a(Ge,{ref:"overflowRef",updateCounter:this.updateCounter,getCounter:this.getCounter,style:{width:"100%",display:"flex",overflow:"hidden"}},{default:w,counter:V}):_?w().concat(W):w(),A=S?()=>a("div",{class:`${i}-base-selection-popover`},B?w():this.selectedOptions.map(x)):void 0,j=S?{show:this.showTagsPanel,trigger:"hover",overlap:!0,placement:"top",width:"trigger",onUpdateShow:this.onPopoverUpdateShow,theme:this.mergedTheme.peers.Popover,themeOverrides:this.mergedTheme.peerOverrides.Popover}:null,N=(this.selected?!1:this.active?!this.pattern&&!this.isComposing:!0)?a("div",{class:`${i}-base-selection-placeholder ${i}-base-selection-overlay`},a("div",{class:`${i}-base-selection-placeholder__inner`},this.placeholder)):null,J=b?a("div",{ref:"patternInputWrapperRef",class:`${i}-base-selection-tags`},C,B?null:D,g):a("div",{ref:"multipleElRef",class:`${i}-base-selection-tags`,tabindex:v?void 0:0},C,g);y=a(It,null,S?a(Pt,Object.assign({},j,{scrollable:!0,style:"max-height: calc(var(--v-target-height) * 6.6);"}),{trigger:()=>J,default:A}):J,N)}else if(b){const k=this.pattern||this.isComposing,x=this.active?!k:!this.selected,w=this.active?!1:this.selected;y=a("div",{ref:"patternInputWrapperRef",class:`${i}-base-selection-label`},a("input",Object.assign({},this.inputProps,{ref:"patternInputRef",class:`${i}-base-selection-input`,value:this.active?this.pattern:"",placeholder:"",readonly:v,disabled:v,tabindex:-1,autofocus:this.autofocus,onFocus:this.handlePatternInputFocus,onBlur:this.handlePatternInputBlur,onInput:this.handlePatternInputInput,onCompositionstart:this.handleCompositionStart,onCompositionend:this.handleCompositionEnd})),w?a("div",{class:`${i}-base-selection-label__render-label ${i}-base-selection-overlay`,key:"input"},a("div",{class:`${i}-base-selection-overlay__wrapper`},f?f({option:this.selectedOption,handleClose:()=>{}}):T?T(this.selectedOption,!0):Oe(this.label,this.selectedOption,!0))):null,x?a("div",{class:`${i}-base-selection-placeholder ${i}-base-selection-overlay`,key:"placeholder"},a("div",{class:`${i}-base-selection-overlay__wrapper`},this.filterablePlaceholder)):null,g)}else y=a("div",{ref:"singleElRef",class:`${i}-base-selection-label`,tabindex:this.disabled?void 0:0},this.label!==void 0?a("div",{class:`${i}-base-selection-input`,title:Qt(this.label),key:"input"},a("div",{class:`${i}-base-selection-input__content`},f?f({option:this.selectedOption,handleClose:()=>{}}):T?T(this.selectedOption,!0):Oe(this.label,this.selectedOption,!0))):a("div",{class:`${i}-base-selection-placeholder ${i}-base-selection-overlay`,key:"placeholder"},a("div",{class:`${i}-base-selection-placeholder__inner`},this.placeholder)),g);return a("div",{ref:"selfRef",class:[`${i}-base-selection`,this.themeClass,e&&`${i}-base-selection--${e}-status`,{[`${i}-base-selection--active`]:this.active,[`${i}-base-selection--selected`]:this.selected||this.active&&this.pattern,[`${i}-base-selection--disabled`]:this.disabled,[`${i}-base-selection--multiple`]:this.multiple,[`${i}-base-selection--focus`]:this.focused}],style:this.cssVars,onClick:this.onClick,onMouseenter:this.handleMouseEnter,onMouseleave:this.handleMouseLeave,onKeydown:this.onKeydown,onFocusin:this.handleFocusin,onFocusout:this.handleFocusout,onMousedown:this.handleMouseDown},y,P?a("div",{class:`${i}-base-selection__border`}):null,P?a("div",{class:`${i}-base-selection__state-border`}):null)}}),nn=re([m("select",`
 z-index: auto;
 outline: none;
 width: 100%;
 position: relative;
 `),m("select-menu",`
 margin: 4px 0;
 box-shadow: var(--n-menu-box-shadow);
 `,[Bt({originalTransition:"background-color .3s var(--n-bezier), box-shadow .3s var(--n-bezier)"})])]),on=Object.assign(Object.assign({},Te.props),{to:Ue.propTo,bordered:{type:Boolean,default:void 0},clearable:Boolean,clearFilterAfterSelect:{type:Boolean,default:!0},options:{type:Array,default:()=>[]},defaultValue:{type:[String,Number,Array],default:null},keyboard:{type:Boolean,default:!0},value:[String,Number,Array],placeholder:String,menuProps:Object,multiple:Boolean,size:String,filterable:Boolean,disabled:{type:Boolean,default:void 0},remote:Boolean,loading:Boolean,filter:Function,placement:{type:String,default:"bottom-start"},widthMode:{type:String,default:"trigger"},tag:Boolean,onCreate:Function,fallbackOption:{type:[Function,Boolean],default:void 0},show:{type:Boolean,default:void 0},showArrow:{type:Boolean,default:!0},maxTagCount:[Number,String],consistentMenuWidth:{type:Boolean,default:!0},virtualScroll:{type:Boolean,default:!0},labelField:{type:String,default:"label"},valueField:{type:String,default:"value"},childrenField:{type:String,default:"children"},renderLabel:Function,renderOption:Function,renderTag:Function,"onUpdate:value":[Function,Array],inputProps:Object,nodeProps:Function,ignoreComposition:{type:Boolean,default:!0},showOnFocus:Boolean,onUpdateValue:[Function,Array],onBlur:[Function,Array],onClear:[Function,Array],onFocus:[Function,Array],onScroll:[Function,Array],onSearch:[Function,Array],onUpdateShow:[Function,Array],"onUpdate:show":[Function,Array],displayDirective:{type:String,default:"show"},resetMenuOnOptionsChange:{type:Boolean,default:!0},status:String,showCheckmark:{type:Boolean,default:!0},onChange:[Function,Array],items:Array}),an=Ne({name:"Select",props:on,setup(e){const{mergedClsPrefixRef:F,mergedBorderedRef:O,namespaceRef:v,inlineThemeDisabled:b}=zt(e),E=Te("Select","-select",nn,At,e,F),P=h(e.defaultValue),i=ne(e,"value"),I=qe(i,P),f=h(!1),T=h(""),B=z(()=>{const{valueField:t,childrenField:o}=e,r=Jt(t,o);return $t($.value,r)}),_=z(()=>kt(N.value,e.valueField,e.childrenField)),S=h(!1),g=qe(ne(e,"show"),S),y=h(null),k=h(null),x=h(null),{localeRef:w}=Et("Select"),D=z(()=>{var t;return(t=e.placeholder)!==null&&t!==void 0?t:w.value.placeholder}),V=Dt(e,["items","options"]),W=[],C=h([]),A=h([]),j=h(new Map),oe=z(()=>{const{fallbackOption:t}=e;if(t===void 0){const{labelField:o,valueField:r}=e;return c=>({[o]:String(c),[r]:c})}return t===!1?!1:o=>Object.assign(t(o),{value:o})}),N=z(()=>A.value.concat(C.value).concat(V.value)),J=z(()=>{const{filter:t}=e;if(t)return t;const{labelField:o,valueField:r}=e;return(c,s)=>{if(!s)return!1;const d=s[o];if(typeof d=="string")return Le(c,d);const u=s[r];return typeof u=="string"?Le(c,u):typeof u=="number"?Le(c,String(u)):!1}}),$=z(()=>{if(e.remote)return V.value;{const{value:t}=N,{value:o}=T;return!o.length||!e.filterable?t:Wt(t,J.value,o,e.childrenField)}});function le(t){const o=e.remote,{value:r}=j,{value:c}=_,{value:s}=oe,d=[];return t.forEach(u=>{if(c.has(u))d.push(c.get(u));else if(o&&r.has(u))d.push(r.get(u));else if(s){const M=s(u);M&&d.push(M)}}),d}const se=z(()=>{if(e.multiple){const{value:t}=I;return Array.isArray(t)?le(t):[]}return null}),ue=z(()=>{const{value:t}=I;return!e.multiple&&!Array.isArray(t)?t===null?null:le([t])[0]||null:null}),Q=Vt(e),{mergedSizeRef:de,mergedDisabledRef:X,mergedStatusRef:Y}=Q;function K(t,o){const{onChange:r,"onUpdate:value":c,onUpdateValue:s}=e,{nTriggerFormChange:d,nTriggerFormInput:u}=Q;r&&U(r,t,o),s&&U(s,t,o),c&&U(c,t,o),P.value=t,d(),u()}function ce(t){const{onBlur:o}=e,{nTriggerFormBlur:r}=Q;o&&U(o,t),r()}function Se(){const{onClear:t}=e;t&&U(t)}function Re(t){const{onFocus:o,showOnFocus:r}=e,{nTriggerFormFocus:c}=Q;o&&U(o,t),c(),r&&Z()}function Me(t){const{onSearch:o}=e;o&&U(o,t)}function _e(t){const{onScroll:o}=e;o&&U(o,t)}function he(){var t;const{remote:o,multiple:r}=e;if(o){const{value:c}=j;if(r){const{valueField:s}=e;(t=se.value)===null||t===void 0||t.forEach(d=>{c.set(d[s],d)})}else{const s=ue.value;s&&c.set(s[e.valueField],s)}}}function fe(t){const{onUpdateShow:o,"onUpdate:show":r}=e;o&&U(o,t),r&&U(r,t),S.value=t}function Z(){X.value||(fe(!0),S.value=!0,e.filterable&&ye())}function L(){fe(!1)}function ve(){T.value="",A.value=W}const ee=h(!1);function Pe(){e.filterable&&(ee.value=!0)}function ie(){e.filterable&&(ee.value=!1,g.value||ve())}function ae(){X.value||(g.value?e.filterable?ye():L():Z())}function Ie(t){var o,r;!((r=(o=x.value)===null||o===void 0?void 0:o.selfRef)===null||r===void 0)&&r.contains(t.relatedTarget)||(f.value=!1,ce(t),L())}function Be(t){Re(t),f.value=!0}function ze(t){f.value=!0}function be(t){var o;!((o=y.value)===null||o===void 0)&&o.$el.contains(t.relatedTarget)||(f.value=!1,ce(t),L())}function ge(){var t;(t=y.value)===null||t===void 0||t.focus(),L()}function H(t){var o;g.value&&(!((o=y.value)===null||o===void 0)&&o.$el.contains(Zt(t))||L())}function n(t){if(!Array.isArray(t))return[];if(oe.value)return Array.from(t);{const{remote:o}=e,{value:r}=_;if(o){const{value:c}=j;return t.filter(s=>r.has(s)||c.has(s))}else return t.filter(c=>r.has(c))}}function l(t){p(t.rawNode)}function p(t){if(X.value)return;const{tag:o,remote:r,clearFilterAfterSelect:c,valueField:s}=e;if(o&&!r){const{value:d}=A,u=d[0]||null;if(u){const M=C.value;M.length?M.push(u):C.value=[u],A.value=W}}if(r&&j.value.set(t[s],t),e.multiple){const d=n(I.value),u=d.findIndex(M=>M===t[s]);if(~u){if(d.splice(u,1),o&&!r){const M=pe(t[s]);~M&&(C.value.splice(M,1),c&&(T.value=""))}}else d.push(t[s]),c&&(T.value="");K(d,le(d))}else{if(o&&!r){const d=pe(t[s]);~d?C.value=[C.value[d]]:C.value=W}we(),L(),K(t[s],t)}}function pe(t){return C.value.findIndex(r=>r[e.valueField]===t)}function Ae(t){g.value||Z();const{value:o}=t.target;T.value=o;const{tag:r,remote:c}=e;if(Me(o),r&&!c){if(!o){A.value=W;return}const{onCreate:s}=e,d=s?s(o):{[e.labelField]:o,[e.valueField]:o},{valueField:u}=e;V.value.some(M=>M[u]===d[u])||C.value.some(M=>M[u]===d[u])?A.value=W:A.value=[d]}}function $e(t){t.stopPropagation();const{multiple:o}=e;!o&&e.filterable&&L(),Se(),o?K([],[]):K(null,null)}function ke(t){!Ze(t,"action")&&!Ze(t,"empty")&&t.preventDefault()}function Ee(t){_e(t)}function me(t){var o,r,c,s,d;if(!e.keyboard){t.preventDefault();return}switch(t.key){case" ":if(e.filterable)break;t.preventDefault();case"Enter":if(!(!((o=y.value)===null||o===void 0)&&o.isComposing)){if(g.value){const u=(r=x.value)===null||r===void 0?void 0:r.getPendingTmNode();u?l(u):e.filterable||(L(),we())}else if(Z(),e.tag&&ee.value){const u=A.value[0];if(u){const M=u[e.valueField],{value:Ce}=I;e.multiple&&Array.isArray(Ce)&&Ce.some(Ve=>Ve===M)||p(u)}}}t.preventDefault();break;case"ArrowUp":if(t.preventDefault(),e.loading)return;g.value&&((c=x.value)===null||c===void 0||c.prev());break;case"ArrowDown":if(t.preventDefault(),e.loading)return;g.value?(s=x.value)===null||s===void 0||s.next():Z();break;case"Escape":g.value&&(Gt(t),L()),(d=y.value)===null||d===void 0||d.focus();break}}function we(){var t;(t=y.value)===null||t===void 0||t.focus()}function ye(){var t;(t=y.value)===null||t===void 0||t.focusInput()}function De(){var t;g.value&&((t=k.value)===null||t===void 0||t.syncPosition())}he(),Fe(ne(e,"options"),he);const We={focus:()=>{var t;(t=y.value)===null||t===void 0||t.focus()},blur:()=>{var t;(t=y.value)===null||t===void 0||t.blur()}},xe=z(()=>{const{self:{menuBoxShadow:t}}=E.value;return{"--n-menu-box-shadow":t}}),q=b?Xe("select",void 0,xe,e):void 0;return Object.assign(Object.assign({},We),{mergedStatus:Y,mergedClsPrefix:F,mergedBordered:O,namespace:v,treeMate:B,isMounted:jt(),triggerRef:y,menuRef:x,pattern:T,uncontrolledShow:S,mergedShow:g,adjustedTo:Ue(e),uncontrolledValue:P,mergedValue:I,followerRef:k,localizedPlaceholder:D,selectedOption:ue,selectedOptions:se,mergedSize:de,mergedDisabled:X,focused:f,activeWithoutMenuOpen:ee,inlineThemeDisabled:b,onTriggerInputFocus:Pe,onTriggerInputBlur:ie,handleTriggerOrMenuResize:De,handleMenuFocus:ze,handleMenuBlur:be,handleMenuTabOut:ge,handleTriggerClick:ae,handleToggle:l,handleDeleteOption:p,handlePatternInput:Ae,handleClear:$e,handleTriggerBlur:Ie,handleTriggerFocus:Be,handleKeydown:me,handleMenuAfterLeave:ve,handleMenuClickOutside:H,handleMenuScroll:Ee,handleMenuKeydown:me,handleMenuMousedown:ke,mergedTheme:E,cssVars:b?void 0:xe,themeClass:q==null?void 0:q.themeClass,onRender:q==null?void 0:q.onRender})},render(){return a("div",{class:`${this.mergedClsPrefix}-select`},a(Lt,null,{default:()=>[a(Ut,null,{default:()=>a(tn,{ref:"triggerRef",inlineThemeDisabled:this.inlineThemeDisabled,status:this.mergedStatus,inputProps:this.inputProps,clsPrefix:this.mergedClsPrefix,showArrow:this.showArrow,maxTagCount:this.maxTagCount,bordered:this.mergedBordered,active:this.activeWithoutMenuOpen||this.mergedShow,pattern:this.pattern,placeholder:this.localizedPlaceholder,selectedOption:this.selectedOption,selectedOptions:this.selectedOptions,multiple:this.multiple,renderTag:this.renderTag,renderLabel:this.renderLabel,filterable:this.filterable,clearable:this.clearable,disabled:this.mergedDisabled,size:this.mergedSize,theme:this.mergedTheme.peers.InternalSelection,labelField:this.labelField,valueField:this.valueField,themeOverrides:this.mergedTheme.peerOverrides.InternalSelection,loading:this.loading,focused:this.focused,onClick:this.handleTriggerClick,onDeleteOption:this.handleDeleteOption,onPatternInput:this.handlePatternInput,onClear:this.handleClear,onBlur:this.handleTriggerBlur,onFocus:this.handleTriggerFocus,onKeydown:this.handleKeydown,onPatternBlur:this.onTriggerInputBlur,onPatternFocus:this.onTriggerInputFocus,onResize:this.handleTriggerOrMenuResize,ignoreComposition:this.ignoreComposition},{arrow:()=>{var e,F;return[(F=(e=this.$slots).arrow)===null||F===void 0?void 0:F.call(e)]}})}),a(Nt,{ref:"followerRef",show:this.mergedShow,to:this.adjustedTo,teleportDisabled:this.adjustedTo===Ue.tdkey,containerClass:this.namespace,width:this.consistentMenuWidth?"target":void 0,minWidth:"target",placement:this.placement},{default:()=>a(Kt,{name:"fade-in-scale-up-transition",appear:this.isMounted,onAfterLeave:this.handleMenuAfterLeave},{default:()=>{var e,F,O;return this.mergedShow||this.displayDirective==="show"?((e=this.onRender)===null||e===void 0||e.call(this),Ht(a(Yt,Object.assign({},this.menuProps,{ref:"menuRef",onResize:this.handleTriggerOrMenuResize,inlineThemeDisabled:this.inlineThemeDisabled,virtualScroll:this.consistentMenuWidth&&this.virtualScroll,class:[`${this.mergedClsPrefix}-select-menu`,this.themeClass,(F=this.menuProps)===null||F===void 0?void 0:F.class],clsPrefix:this.mergedClsPrefix,focusable:!0,labelField:this.labelField,valueField:this.valueField,autoPending:!0,nodeProps:this.nodeProps,theme:this.mergedTheme.peers.InternalSelectMenu,themeOverrides:this.mergedTheme.peerOverrides.InternalSelectMenu,treeMate:this.treeMate,multiple:this.multiple,size:"medium",renderOption:this.renderOption,renderLabel:this.renderLabel,value:this.mergedValue,style:[(O=this.menuProps)===null||O===void 0?void 0:O.style,this.cssVars],onToggle:this.handleToggle,onScroll:this.handleMenuScroll,onFocus:this.handleMenuFocus,onBlur:this.handleMenuBlur,onKeydown:this.handleMenuKeydown,onTabOut:this.handleMenuTabOut,onMousedown:this.handleMenuMousedown,show:this.mergedShow,showCheckmark:this.showCheckmark,resetMenuOnOptionsChange:this.resetMenuOnOptionsChange}),{empty:()=>{var v,b;return[(b=(v=this.$slots).empty)===null||b===void 0?void 0:b.call(v)]},action:()=>{var v,b;return[(b=(v=this.$slots).action)===null||b===void 0?void 0:b.call(v)]}}),this.displayDirective==="show"?[[qt,this.mergedShow],[Ye,this.handleMenuClickOutside,void 0,{capture:!0}]]:[[Ye,this.handleMenuClickOutside,void 0,{capture:!0}]])):null}})})]}))}});export{an as _};
