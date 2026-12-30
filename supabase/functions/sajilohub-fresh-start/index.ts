import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.121.0";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\s+/i,"");
  if(!token)return reply({error:"Owner login required"},401);
  const body=await req.json();
  if(body.confirmation!=="RESET SAJILOHUB")return reply({error:"Type RESET SAJILOHUB to confirm this action"},400);
  const url=Deno.env.get("SUPABASE_URL")!,anonKey=Deno.env.get("SUPABASE_ANON_KEY")!,serviceKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const caller=createClient(url,anonKey,{auth:{autoRefreshToken:false,persistSession:false},global:{headers:{Authorization:`Bearer ${token}`}}});
  const {data:authData,error:authError}=await caller.auth.getUser(token);
  if(authError||!authData.user)return reply({error:"Owner session is invalid. Please sign in again."},401);
  const admin=createClient(url,serviceKey,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:org,error:orgError}=await admin.from("sajilohub_organizations").select("id,owner_id").eq("owner_id",authData.user.id).maybeSingle();
  if(orgError||!org)return reply({error:"Only the business owner can reset this workspace."},403);
  const [{data:roleRows,error:roleError},{data:memberRows,error:memberError}]=await Promise.all([
   admin.from("sajilohub_user_accounts").select("user_id").eq("organization_id",org.id),
   admin.from("apna_share_member_accounts").select("auth_user_id").eq("organization_id",org.id).not("auth_user_id","is",null)
  ]);
  if(roleError)throw roleError;if(memberError)throw memberError;
  const accountSet=new Set<string>([...(roleRows||[]).map((x:any)=>x.user_id),...(memberRows||[]).map((x:any)=>x.auth_user_id)]);
  // Include older standalone username registrations only while this project
  // contains a single organization; never sweep accounts across multiple businesses.
  const {count:orgCount,error:countError}=await admin.from("sajilohub_organizations").select("id",{count:"exact",head:true});
  if(countError)throw countError;
  if(orgCount===1){
   for(let page=1;;page++){
    const {data,error}=await admin.auth.admin.listUsers({page,perPage:1000});
    if(error)throw error;
    for(const user of data.users){
     if(user.id!==authData.user.id && user.email?.toLowerCase().endsWith("@login.sajilohub.invalid")) accountSet.add(user.id);
    }
    if(data.users.length<1000)break;
   }
  }
  const accountIds=[...accountSet].filter((id)=>id&&id!==authData.user.id);
  const {data:resetResult,error:resetError}=await caller.rpc("sajilohub_reset_org_data",{p_org_id:org.id,p_owner_id:authData.user.id});
  if(resetError)throw resetError;
  let removedPhotos=0,photoCleanupPending=false;
  if(body.delete_photos===true){
   const bucket=admin.storage.from("apna-share-member-photos");
   const collectFiles=async(folder:string):Promise<string[]>=>{
    const found:string[]=[];
    for(let offset=0;;offset+=1000){
     const {data,error}=await bucket.list(folder,{limit:1000,offset});
     if(error)throw error;
     for(const item of data||[]){
      const path=folder?folder+"/"+item.name:item.name;
      if(item.id)found.push(path);
      else found.push(...await collectFiles(path));
     }
     if(!data||data.length<1000)break;
    }
    return found;
   };
   try{
    const photoPaths=await collectFiles(org.id);
    for(let i=0;i<photoPaths.length;i+=100){
     const {data,error}=await bucket.remove(photoPaths.slice(i,i+100));
     if(error)throw error;
     removedPhotos+=(data||[]).length;
    }
   }catch(photoError){photoCleanupPending=true;}
  }
  const failed:string[]=[];
  for(const userId of accountIds){const {error}=await admin.auth.admin.deleteUser(userId);if(error)failed.push(userId);}
  return reply({ok:true,reset:resetResult,removed_role_accounts:accountIds.length-failed.length,account_cleanup_pending:failed.length,removed_member_photos:removedPhotos,photo_cleanup_pending:photoCleanupPending,message:failed.length?"Business data reset. Some old login accounts could not be deleted; do not reuse those usernames until cleanup is complete.":photoCleanupPending?"Business data reset. Photo deletion needs a retry from the owner.":"Business data reset. Owner login and system code were preserved."});
 }catch(error){return reply({error:error instanceof Error?error.message:"Fresh start failed"},400);}
});
