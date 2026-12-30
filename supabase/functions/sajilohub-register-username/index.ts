import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 try{
  const {username,password}=await req.json();
  const u=String(username||"").trim().toLowerCase();
  if(!/^[a-z0-9][a-z0-9._-]{2,29}$/.test(u)||typeof password!=="string"||password.length<8)throw new Error("Username 3–30 characters (letters, numbers, . _ -); password at least 8 characters.");
  const admin=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{autoRefreshToken:false,persistSession:false}});
  const email=u+"@login.sajilohub.invalid";
  const {data,error}=await admin.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{login_username:u}});
  if(error)throw error;
  return new Response(JSON.stringify({ok:true,user_id:data.user.id}),{headers:{...cors,"Content-Type":"application/json"}});
 }catch(e){
  const message=e instanceof Error?e.message:"Could not create account";
  return new Response(JSON.stringify({error:message}),{status:400,headers:{...cors,"Content-Type":"application/json"}});
 }
});