import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
function hex(s:string){return Array.from(new TextEncoder().encode(s.toLowerCase()),b=>b.toString(16).padStart(2,"0")).join("")}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const {action,username,password,business_id}=await req.json();
  const u=String(username||"").trim().toLowerCase(),p=String(password||""),bid=String(business_id||"").trim();
  if(action!=="login"&&action!=="register")throw new Error("Invalid account action.");
  if(!/^[a-z0-9][a-z0-9._-]{2,29}$/.test(u)||!p||!bid)throw new Error("Enter a valid username, password and shop.");
  if(action==="register"&&p.length<8)throw new Error("New passwords must contain at least 8 characters.");
  const url=Deno.env.get("SUPABASE_URL")!,serviceKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,anonKey=Deno.env.get("SUPABASE_ANON_KEY")!;
  const admin=createClient(url,serviceKey,{auth:{autoRefreshToken:false,persistSession:false}});
  const authEmail="u"+hex(u)+"."+bid.replace(/-/g,"")+"@customer-login.invalid";
  let resolvedEmail="";
  const {data:localProfiles,error:localError}=await admin.from("sajilohub_customer_profiles").select("user_id").eq("business_id",bid).eq("username",u).limit(5);
  if(localError)throw localError;
  let ids=[...new Set((localProfiles||[]).map((x:any)=>String(x.user_id)).filter(Boolean))];
  if(ids.length!==1){
   const {data:profiles,error:profileError}=await admin.from("sajilohub_customer_profiles").select("user_id").eq("username",u).limit(20);
   if(profileError)throw profileError;
   ids=[...new Set((profiles||[]).map((x:any)=>String(x.user_id)).filter(Boolean))];
  }
  if(ids.length>1)throw new Error("This username is linked to multiple customer accounts. Please contact the shop admin.");
  if(ids.length===1){
   const {data,error}=await admin.auth.admin.getUserById(ids[0]);
   if(error)throw error;
   resolvedEmail=data.user?.email||"";
  }else{
   const {data,error}=await admin.auth.admin.listUsers({page:1,perPage:1000});
   if(error)throw error;
   const existing=data.users.find(x=>(x.email||"").toLowerCase()===authEmail.toLowerCase());
   resolvedEmail=existing?.email||"";
  }
  if(action==="register"&&!resolvedEmail){
   const {data,error}=await admin.auth.admin.createUser({email:authEmail,password:p,email_confirm:true,user_metadata:{login_username:u,account_type:"customer"}});
   if(error)throw error;
   resolvedEmail=data.user.email||authEmail;
  }
  if(!resolvedEmail)throw new Error("Username not found. Please register first.");
  const client=createClient(url,anonKey,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data,error}=await client.auth.signInWithPassword({email:resolvedEmail,password:p});
  if(error)throw new Error(action==="register"?"This username already exists. Enter your existing password to use the same customer account.":"Invalid username or password.");
  if(!data.session)throw new Error("Login session could not be created.");
  return reply({ok:true,session:{access_token:data.session.access_token,refresh_token:data.session.refresh_token}});
 }catch(e){const x=e as any;const message=typeof x?.message==="string"?x.message:typeof x?.error_description==="string"?x.error_description:typeof x==="string"?x:"Customer login failed";console.error("sajilohub-customer-auth failure",{message,code:x?.code||null,details:x?.details||null,hint:x?.hint||null});return reply({error:message,code:x?.code||undefined},400)}
});