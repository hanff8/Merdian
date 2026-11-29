import{e as o,f as e,al as D,g as m,ab as j,ad as L,ae as V,d as O,k as H,l as M,h as A,n as F,bn as N,bH as Q,j as d,bI as q,bQ as J,m as R,ah as U,bR as X}from"./index-50a5a846.js";function E(r,l="default",s=[]){const{children:c}=r;if(c!==null&&typeof c=="object"&&!Array.isArray(c)){const h=c[l];if(typeof h=="function")return h()}return s}const G="DESCRIPTION_ITEM_FLAG";function Y(r){return typeof r=="object"&&r&&!Array.isArray(r)?r.type&&r.type[G]:!1}const Z=o([e("descriptions",{fontSize:"var(--n-font-size)"},[e("descriptions-separator",`
 display: inline-block;
 margin: 0 8px 0 2px;
 `),e("descriptions-table-wrapper",[e("descriptions-table",[e("descriptions-table-row",[e("descriptions-table-header",{padding:"var(--n-th-padding)"}),e("descriptions-table-content",{padding:"var(--n-td-padding)"})])])]),D("bordered",[e("descriptions-table-wrapper",[e("descriptions-table",[e("descriptions-table-row",[o("&:last-child",[e("descriptions-table-content",{paddingBottom:0})])])])])]),m("left-label-placement",[e("descriptions-table-content",[o("> *",{verticalAlign:"top"})])]),m("left-label-align",[o("th",{textAlign:"left"})]),m("center-label-align",[o("th",{textAlign:"center"})]),m("right-label-align",[o("th",{textAlign:"right"})]),m("bordered",[e("descriptions-table-wrapper",`
 border-radius: var(--n-border-radius);
 overflow: hidden;
 background: var(--n-merged-td-color);
 border: 1px solid var(--n-merged-border-color);
 `,[e("descriptions-table",[e("descriptions-table-row",[o("&:not(:last-child)",[e("descriptions-table-content",{borderBottom:"1px solid var(--n-merged-border-color)"}),e("descriptions-table-header",{borderBottom:"1px solid var(--n-merged-border-color)"})]),e("descriptions-table-header",`
 font-weight: 400;
 background-clip: padding-box;
 background-color: var(--n-merged-th-color);
 `,[o("&:not(:last-child)",{borderRight:"1px solid var(--n-merged-border-color)"})]),e("descriptions-table-content",[o("&:not(:last-child)",{borderRight:"1px solid var(--n-merged-border-color)"})])])])])]),e("descriptions-header",`
 font-weight: var(--n-th-font-weight);
 font-size: 18px;
 transition: color .3s var(--n-bezier);
 line-height: var(--n-line-height);
 margin-bottom: 16px;
 color: var(--n-title-text-color);
 `),e("descriptions-table-wrapper",`
 transition:
 background-color .3s var(--n-bezier),
 border-color .3s var(--n-bezier);
 `,[e("descriptions-table",`
 width: 100%;
 border-collapse: separate;
 border-spacing: 0;
 box-sizing: border-box;
 `,[e("descriptions-table-row",`
 box-sizing: border-box;
 transition: border-color .3s var(--n-bezier);
 `,[e("descriptions-table-header",`
 font-weight: var(--n-th-font-weight);
 line-height: var(--n-line-height);
 display: table-cell;
 box-sizing: border-box;
 color: var(--n-th-text-color);
 transition:
 color .3s var(--n-bezier),
 background-color .3s var(--n-bezier),
 border-color .3s var(--n-bezier);
 `),e("descriptions-table-content",`
 vertical-align: top;
 line-height: var(--n-line-height);
 display: table-cell;
 box-sizing: border-box;
 color: var(--n-td-text-color);
 transition:
 color .3s var(--n-bezier),
 background-color .3s var(--n-bezier),
 border-color .3s var(--n-bezier);
 `,[j("content",`
 transition: color .3s var(--n-bezier);
 display: inline-block;
 color: var(--n-td-text-color);
 `)]),j("label",`
 font-weight: var(--n-th-font-weight);
 transition: color .3s var(--n-bezier);
 display: inline-block;
 margin-right: 14px;
 color: var(--n-th-text-color);
 `)])])])]),e("descriptions-table-wrapper",`
 --n-merged-th-color: var(--n-th-color);
 --n-merged-td-color: var(--n-td-color);
 --n-merged-border-color: var(--n-border-color);
 `),L(e("descriptions-table-wrapper",`
 --n-merged-th-color: var(--n-th-color-modal);
 --n-merged-td-color: var(--n-td-color-modal);
 --n-merged-border-color: var(--n-border-color-modal);
 `)),V(e("descriptions-table-wrapper",`
 --n-merged-th-color: var(--n-th-color-popover);
 --n-merged-td-color: var(--n-td-color-popover);
 --n-merged-border-color: var(--n-border-color-popover);
 `))]),ee=Object.assign(Object.assign({},M.props),{title:String,column:{type:Number,default:3},columns:Number,labelPlacement:{type:String,default:"top"},labelAlign:{type:String,default:"left"},separator:{type:String,default:":"},size:{type:String,default:"medium"},bordered:Boolean,labelStyle:[Object,String],contentStyle:[Object,String]}),le=O({name:"Descriptions",props:ee,setup(r){const{mergedClsPrefixRef:l,inlineThemeDisabled:s}=H(r),c=M("Descriptions","-descriptions",Z,J,r,l),h=A(()=>{const{size:a,bordered:i}=r,{common:{cubicBezierEaseInOut:g},self:{titleTextColor:n,thColor:P,thColorModal:f,thColorPopover:$,thTextColor:k,thFontWeight:T,tdTextColor:_,tdColor:t,tdColorModal:x,tdColorPopover:B,borderColor:b,borderColorModal:v,borderColorPopover:C,borderRadius:y,lineHeight:u,[R("fontSize",a)]:z,[R(i?"thPaddingBordered":"thPadding",a)]:w,[R(i?"tdPaddingBordered":"tdPadding",a)]:S}}=c.value;return{"--n-title-text-color":n,"--n-th-padding":w,"--n-td-padding":S,"--n-font-size":z,"--n-bezier":g,"--n-th-font-weight":T,"--n-line-height":u,"--n-th-text-color":k,"--n-td-text-color":_,"--n-th-color":P,"--n-th-color-modal":f,"--n-th-color-popover":$,"--n-td-color":t,"--n-td-color-modal":x,"--n-td-color-popover":B,"--n-border-radius":y,"--n-border-color":b,"--n-border-color-modal":v,"--n-border-color-popover":C}}),p=s?F("descriptions",A(()=>{let a="";const{size:i,bordered:g}=r;return g&&(a+="a"),a+=i[0],a}),h,r):void 0;return{mergedClsPrefix:l,cssVars:s?void 0:h,themeClass:p==null?void 0:p.themeClass,onRender:p==null?void 0:p.onRender,compitableColumn:N(r,["columns","column"]),inlineThemeDisabled:s}},render(){const r=this.$slots.default,l=r?Q(r()):[];l.length;const{compitableColumn:s,labelPlacement:c,labelAlign:h,size:p,bordered:a,title:i,cssVars:g,mergedClsPrefix:n,separator:P,onRender:f}=this;f==null||f();const $=l.filter(t=>Y(t)),k={span:0,row:[],secondRow:[],rows:[]},_=$.reduce((t,x,B)=>{const b=x.props||{},v=$.length-1===B,C=["label"in b?b.label:E(x,"label")],y=[E(x)],u=b.span||1,z=t.span;t.span+=u;const w=b.labelStyle||b["label-style"]||this.labelStyle,S=b.contentStyle||b["content-style"]||this.contentStyle;if(c==="left")a?t.row.push(d("th",{class:`${n}-descriptions-table-header`,colspan:1,style:w},C),d("td",{class:`${n}-descriptions-table-content`,colspan:v?(s-z)*2+1:u*2-1,style:S},y)):t.row.push(d("td",{class:`${n}-descriptions-table-content`,colspan:v?(s-z)*2:u*2},d("span",{class:`${n}-descriptions-table-content__label`,style:w},[...C,P&&d("span",{class:`${n}-descriptions-separator`},P)]),d("span",{class:`${n}-descriptions-table-content__content`,style:S},y)));else{const I=v?(s-z)*2:u*2;t.row.push(d("th",{class:`${n}-descriptions-table-header`,colspan:I,style:w},C)),t.secondRow.push(d("td",{class:`${n}-descriptions-table-content`,colspan:I,style:S},y))}return(t.span>=s||v)&&(t.span=0,t.row.length&&(t.rows.push(t.row),t.row=[]),c!=="left"&&t.secondRow.length&&(t.rows.push(t.secondRow),t.secondRow=[])),t},k).rows.map(t=>d("tr",{class:`${n}-descriptions-table-row`},t));return d("div",{style:g,class:[`${n}-descriptions`,this.themeClass,`${n}-descriptions--${c}-label-placement`,`${n}-descriptions--${h}-label-align`,`${n}-descriptions--${p}-size`,a&&`${n}-descriptions--bordered`]},i||this.$slots.header?d("div",{class:`${n}-descriptions-header`},i||q(this,"header")):null,d("div",{class:`${n}-descriptions-table-wrapper`},d("table",{class:`${n}-descriptions-table`},d("tbody",null,_))))}}),oe={label:String,span:{type:Number,default:1},labelStyle:[Object,String],contentStyle:[Object,String]},de=O({name:"DescriptionsItem",[G]:!0,props:oe,render(){return null}}),re=o([e("table",`
 font-size: var(--n-font-size);
 font-variant-numeric: tabular-nums;
 line-height: var(--n-line-height);
 width: 100%;
 border-radius: var(--n-border-radius) var(--n-border-radius) 0 0;
 text-align: left;
 border-collapse: separate;
 border-spacing: 0;
 overflow: hidden;
 background-color: var(--n-td-color);
 border-color: var(--n-merged-border-color);
 transition:
 background-color .3s var(--n-bezier),
 border-color .3s var(--n-bezier),
 color .3s var(--n-bezier);
 --n-merged-border-color: var(--n-border-color);
 `,[o("th",`
 white-space: nowrap;
 transition:
 background-color .3s var(--n-bezier),
 border-color .3s var(--n-bezier),
 color .3s var(--n-bezier);
 text-align: inherit;
 padding: var(--n-th-padding);
 vertical-align: inherit;
 text-transform: none;
 border: 0px solid var(--n-merged-border-color);
 font-weight: var(--n-th-font-weight);
 color: var(--n-th-text-color);
 background-color: var(--n-th-color);
 border-bottom: 1px solid var(--n-merged-border-color);
 border-right: 1px solid var(--n-merged-border-color);
 `,[o("&:last-child",`
 border-right: 0px solid var(--n-merged-border-color);
 `)]),o("td",`
 transition:
 background-color .3s var(--n-bezier),
 border-color .3s var(--n-bezier),
 color .3s var(--n-bezier);
 padding: var(--n-td-padding);
 color: var(--n-td-text-color);
 background-color: var(--n-td-color);
 border: 0px solid var(--n-merged-border-color);
 border-right: 1px solid var(--n-merged-border-color);
 border-bottom: 1px solid var(--n-merged-border-color);
 `,[o("&:last-child",`
 border-right: 0px solid var(--n-merged-border-color);
 `)]),m("bordered",`
 border: 1px solid var(--n-merged-border-color);
 border-radius: var(--n-border-radius);
 `,[o("tr",[o("&:last-child",[o("td",`
 border-bottom: 0 solid var(--n-merged-border-color);
 `)])])]),m("single-line",[o("th",`
 border-right: 0px solid var(--n-merged-border-color);
 `),o("td",`
 border-right: 0px solid var(--n-merged-border-color);
 `)]),m("single-column",[o("tr",[o("&:not(:last-child)",[o("td",`
 border-bottom: 0px solid var(--n-merged-border-color);
 `)])])]),m("striped",[o("tr:nth-of-type(even)",[o("td","background-color: var(--n-td-color-striped)")])]),D("bottom-bordered",[o("tr",[o("&:last-child",[o("td",`
 border-bottom: 0px solid var(--n-merged-border-color);
 `)])])])]),L(e("table",`
 background-color: var(--n-td-color-modal);
 --n-merged-border-color: var(--n-border-color-modal);
 `,[o("th",`
 background-color: var(--n-th-color-modal);
 `),o("td",`
 background-color: var(--n-td-color-modal);
 `)])),V(e("table",`
 background-color: var(--n-td-color-popover);
 --n-merged-border-color: var(--n-border-color-popover);
 `,[o("th",`
 background-color: var(--n-th-color-popover);
 `),o("td",`
 background-color: var(--n-td-color-popover);
 `)]))]),te=Object.assign(Object.assign({},M.props),{bordered:{type:Boolean,default:!0},bottomBordered:{type:Boolean,default:!0},singleLine:{type:Boolean,default:!0},striped:Boolean,singleColumn:Boolean,size:{type:String,default:"medium"}}),ie=O({name:"Table",props:te,setup(r){const{mergedClsPrefixRef:l,inlineThemeDisabled:s,mergedRtlRef:c}=H(r),h=M("Table","-table",re,X,r,l),p=U("Table",c,l),a=A(()=>{const{size:g}=r,{self:{borderColor:n,tdColor:P,tdColorModal:f,tdColorPopover:$,thColor:k,thColorModal:T,thColorPopover:_,thTextColor:t,tdTextColor:x,borderRadius:B,thFontWeight:b,lineHeight:v,borderColorModal:C,borderColorPopover:y,tdColorStriped:u,tdColorStripedModal:z,tdColorStripedPopover:w,[R("fontSize",g)]:S,[R("tdPadding",g)]:I,[R("thPadding",g)]:W},common:{cubicBezierEaseInOut:K}}=h.value;return{"--n-bezier":K,"--n-td-color":P,"--n-td-color-modal":f,"--n-td-color-popover":$,"--n-td-text-color":x,"--n-border-color":n,"--n-border-color-modal":C,"--n-border-color-popover":y,"--n-border-radius":B,"--n-font-size":S,"--n-th-color":k,"--n-th-color-modal":T,"--n-th-color-popover":_,"--n-th-font-weight":b,"--n-th-text-color":t,"--n-line-height":v,"--n-td-padding":I,"--n-th-padding":W,"--n-td-color-striped":u,"--n-td-color-striped-modal":z,"--n-td-color-striped-popover":w}}),i=s?F("table",A(()=>r.size[0]),a,r):void 0;return{rtlEnabled:p,mergedClsPrefix:l,cssVars:s?void 0:a,themeClass:i==null?void 0:i.themeClass,onRender:i==null?void 0:i.onRender}},render(){var r;const{mergedClsPrefix:l}=this;return(r=this.onRender)===null||r===void 0||r.call(this),d("table",{class:[`${l}-table`,this.themeClass,{[`${l}-table--rtl`]:this.rtlEnabled,[`${l}-table--bottom-bordered`]:this.bottomBordered,[`${l}-table--bordered`]:this.bordered,[`${l}-table--single-line`]:this.singleLine,[`${l}-table--single-column`]:this.singleColumn,[`${l}-table--striped`]:this.striped}],style:this.cssVars},this.$slots)}});export{le as _,de as a,ie as b};
