import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
const validRoles=["customer","staff","shopkeeper","marketing_manager","delivery_boy"];
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const authHeader=req.headers.get("Authorization")||"";
  const token=authHeader.replace(/^Bearer\s+/i,"");
  if(!token)throw new Error("Admin login required");
  const url=Deno.env.get("SUPABASE_URL")!;
  const secretKeysRaw=Deno.env.get("SUPABASE_SECRET_KEYS");
  const secretKeys=secretKeysRaw?JSON.parse(secretKeysRaw):{};
  const serviceKey=secretKeys.default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!serviceKey)throw new Error("Supabase admin secret key is not configured");
  const anonKey=Deno.env.get("SUPABASE_ANON_KEY")!;
  const caller=createClient(url,anonKey,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:authData,error:authError}=await caller.auth.getUser(token);
  if(authError||!authData.user)throw new Error("Admin session invalid");
  const admin=createClient(url,serviceKey,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:orgs,error:orgError}=await admin.from("sajilohub_organizations").select("id,owner_id").eq("owner_id",authData.user.id);
  if(orgError||!orgs?.length)throw new Error("Only the organization owner can manage accounts");
  const body=await req.json();
  const action=String(body.action||"list");
  const requestedOrgId=String(body.organization_id||"").trim();
  const org=requestedOrgId?orgs.find((item:any)=>item.id===requestedOrgId):orgs.length===1?orgs[0]:null;
  if(action==="list"){
   // Owners may have multiple locally cached dashboards. If a stale local cloudId
   // is supplied, safely fall back to all organizations owned by this authenticated user.
   const orgIds=org?[org.id]:orgs.map((item:any)=>item.id);
   const {data,error}=await admin.from("sajilohub_user_accounts").select("user_id,username,display_name,role,assigned_shops,is_active,created_at,organization_id").in("organization_id",orgIds).order("created_at",{ascending:false});
   if(error){console.error("Account list query failed:",error.message);throw new Error("Account list failed: "+error.message);}
   return reply({ok:true,accounts:data||[]});
  }
  if(!org)throw new Error(orgs.length>1?"Select the active business before managing accounts":"Organization not found or access denied");
  if(action==="create"){
   const username=String(body.username||"").trim().toLowerCase();
   const password=String(body.password||"");
   const role=String(body.role||"");
   if(!/^[a-z0-9][a-z0-9._-]{1,39}$/.test(username))throw new Error("Username: 2–40 characters, letters/numbers/._-");
   if(password.length<6)throw new Error("Password must be at least 6 characters");
   if(!validRoles.includes(role))throw new Error("Invalid account role");
   const email=username+"@login.sajilohub.invalid";
   const {data:created,error:createError}=await admin.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{login_username:username,display_name:String(body.display_name||"").trim()},app_metadata:{sajilohub_role:role,sajilohub_org:org.id}});
   if(createError)throw createError;
   const {error:insertError}=await admin.from("sajilohub_user_accounts").insert({user_id:created.user.id,organization_id:org.id,username,display_name:String(body.display_name||"").trim(),role,assigned_shops:Array.isArray(body.assigned_shops)?body.assigned_shops.map(String):[],created_by:authData.user.id});
   if(insertError){await admin.auth.admin.deleteUser(created.user.id);throw insertError;}
   return reply({ok:true,user_id:created.user.id});
  }
  const userId=String(body.user_id||"");
  if(!userId)throw new Error("Account id required");
  const {data:account,error:accountError}=await admin.from("sajilohub_user_accounts").select("*").eq("organization_id",org.id).eq("user_id",userId).maybeSingle();
  if(accountError||!account)throw new Error("Account not found in this business");
  if(action==="delete"){
   const {error}=await admin.auth.admin.deleteUser(userId);
   if(error)throw error;
   return reply({ok:true,deleted:true});
  }
  if(action==="update"){
   const patch:any={};
   const username=body.username===undefined?account.username:String(body.username).trim().toLowerCase();
   if(!/^[a-z0-9][a-z0-9._-]{1,39}$/.test(username))throw new Error("Username: 2–40 characters, letters/numbers/._-");
   if(body.role!==undefined&&!validRoles.includes(String(body.role)))throw new Error("Invalid account role");
   if(body.username!==undefined&&username!==account.username){
    const {data:dupe}=await admin.from("sajilohub_user_accounts").select("user_id").eq("organization_id",org.id).eq("username",username).maybeSingle();
    if(dupe)throw new Error("Username already exists");
    const {error}=await admin.auth.admin.updateUserById(userId,{email:username+"@login.sajilohub.invalid",user_metadata:{login_username:username}});
    if(error)throw error;
    patch.username=username;
   }
   if(body.password!==undefined&&String(body.password).length){
    if(String(body.password).length<6)throw new Error("Password must be at least 6 characters");
    const {error}=await admin.auth.admin.updateUserById(userId,{password:String(body.password)});
    if(error)throw error;
   }
   if(body.display_name!==undefined)patch.display_name=String(body.display_name).trim();
   if(body.role!==undefined)patch.role=String(body.role);
   if(body.assigned_shops!==undefined)patch.assigned_shops=Array.isArray(body.assigned_shops)?body.assigned_shops.map(String):[];
   if(body.is_active!==undefined)patch.is_active=!!body.is_active;
   patch.updated_at=new Date().toISOString();
   const {error:updateError}=await admin.from("sajilohub_user_accounts").update(patch).eq("user_id",userId).eq("organization_id",org.id);
   if(updateError)throw updateError;
   const {error:metaError}=await admin.auth.admin.updateUserById(userId,{app_metadata:{sajilohub_role:patch.role??account.role,sajilohub_org:org.id,account_active:patch.is_active??account.is_active}});
   if(metaError)throw metaError;
   return reply({ok:true});
  }
  throw new Error("Unknown action");
 }catch(error){
  return reply({error:error instanceof Error?error.message:"Account action failed"},400);
 }
});