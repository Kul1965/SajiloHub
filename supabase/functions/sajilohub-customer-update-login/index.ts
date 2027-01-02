import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import {createClient} from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const reply=(x:unknown,n=200)=>new Response(JSON.stringify(x),{status:n,headers:{...cors,"Content-Type":"application/json"}});
const hex=(s:string)=>Array.from(new TextEncoder().encode(s.toLowerCase()),b=>b.toString(16).padStart(2,"0")).join("");
Deno.serve(async req=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\s+/i,"");if(!token)throw new Error("Please login first");
  const url=Deno.env.get("SUPABASE_URL")!,secret=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}").default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),anon=Deno.env.get("SUPABASE_ANON_KEY")!;
  if(!secret)throw new Error("Account service is not configured");
  const caller=createClient(url,anon,{auth:{autoRefreshToken:false,persistSession:false}}),admin=createClient(url,secret,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:who,error:authErr}=await caller.auth.getUser(token);if(authErr||!who.user)throw new Error("Login expired. Please login again.");
  const body=await req.json(),businessId=String(body.business_id||""),username=String(body.username||"").trim().toLowerCase(),password=String(body.password||"");
  if(!businessId)throw new Error("Shop not found");
  if(username&&!/^[a-z0-9][a-z0-9._-]{2,29}$/.test(username))throw new Error("Username must be 3–30 characters");
  if(password&&password.length<8)throw new Error("Password must be at least 8 characters");
  if(!username&&!password)throw new Error("Enter a new username or password");
  const {data:profile,error:pErr}=await admin.from("sajilohub_customer_profiles").select("username,business_id").eq("user_id",who.user.id).eq("business_id",businessId).maybeSingle();
  if(pErr||!profile)throw new Error("Customer profile not linked to this shop");
  if(username&&username!==profile.username){
   const {data:dupe,error:dErr}=await admin.from("sajilohub_customer_profiles").select("user_id").eq("username",username).neq("user_id",who.user.id).limit(1);
   if(dErr)throw dErr;if(dupe?.length)throw new Error("This username is already used by another customer");
   const email="u"+hex(username)+"@customer-login.invalid";
   const {error:uErr}=await admin.auth.admin.updateUserById(who.user.id,{email,email_confirm:true,user_metadata:{...who.user.user_metadata,login_username:username}});
   if(uErr)throw uErr;
   const {error:saveErr}=await admin.from("sajilohub_customer_profiles").update({username,updated_at:new Date().toISOString()}).eq("user_id",who.user.id);
   if(saveErr)throw saveErr;
  }
  if(password){const {error:pwErr}=await admin.auth.admin.updateUserById(who.user.id,{password});if(pwErr)throw pwErr;}
  return reply({ok:true,username:username||profile.username,password_updated:!!password});
 }catch(e){return reply({error:e instanceof Error?e.message:"Could not update login"},400);}
});