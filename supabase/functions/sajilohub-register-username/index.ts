import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
function hex(s:string){return Array.from(new TextEncoder().encode(s.toLowerCase()),b=>b.toString(16).padStart(2,"0")).join("")}
Deno.serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 try{
  const {username,password,business_id}=await req.json();
  const u=String(username||"").trim().toLowerCase(), bid=String(business_id||"").trim();
  if(!/^[a-z0-9][a-z0-9._-]{2,29}$/.test(u)||typeof password!=="string"||password.length<8||!bid)throw new Error("Username 3–30 characters; password at least 8 characters.");
  const admin=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{autoRefreshToken:false,persistSession:false}});
  const email="u"+hex(u)+"."+bid.replace(/-/g,"")+"@customer-login.invalid";
  const {data:list,error:listError}=await admin.auth.admin.listUsers({page:1,perPage:1000});
  if(listError)throw listError;
  const existing=list.users.find(x=>(x.email||"").toLowerCase()===email.toLowerCase());
  if(existing)return new Response(JSON.stringify({ok:true,user_id:existing.id,existing:true}),{headers:{...cors,"Content-Type":"application/json"}});
  const {data,error}=await admin.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{login_username:u,business_id:bid,account_type:"customer"}});
  if(error)throw error;
  return new Response(JSON.stringify({ok:true,user_id:data.user.id,existing:false}),{headers:{...cors,"Content-Type":"application/json"}});
 }catch(e){return new Response(JSON.stringify({error:e.message||"Could not create account"}),{status:400,headers:{...cors,"Content-Type":"application/json"}})}
});