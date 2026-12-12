-- BRPlayerCharacterBase (4.7)
local BRPlayerCharacterBase = {
    ServerRPC = {},
    ClientRPC = {},
    MulticastRPC = {},
    LuaEventContainer = {},
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_NearDeathGiveupRescue = { Reliable = true, Params = {} }
BRPlayerCharacterBase.ServerRPC.ServerRPC_CarryDeadBox = { Reliable = true, Params = { UEnums.EPropertyClass.Object } }
BRPlayerCharacterBase.ServerRPC.RPC_Server_GmPlayAction = { Reliable = true, Params = { UEnums.EPropertyClass.Int } }
BRPlayerCharacterBase.MulticastRPC.MulticastRPC_GmPlayAction = { Reliable = true, Params = { UEnums.EPropertyClass.Int } }
BRPlayerCharacterBase.ClientRPC.RPC_Client_SetShouldCheckPassWall = { Reliable = true, Params = { UEnums.EPropertyClass.Bool } }

local ENetRole = import("ENetRole")
local EPawnState = import("EPawnState")
local ESpecialMovementType = import("ESpecialMovementType")
local ESpiderSwingMoveState = import("ESpiderSwingMoveState")
local ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
local EParachuteState = import("EParachuteState")
local EMovementMode = import("EMovementMode")
local EStateType = import("EStateType")
local ESTEPoseState = import("ESTEPoseState")
local EGameModeType = import("EGameModeType")
local STExtraGameStateBase = import("STExtraGameStateBase")
local UKismetSystemLibrary = import("KismetSystemLibrary")
local USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
local GameplayData = require("GameLua.GameCore.Data.GameplayData")
local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
local MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

function BRPlayerCharacterBase:ctor() end

function BRPlayerCharacterBase:_PostConstruct()
    BRPlayerCharacterBase.__super._PostConstruct(self)
    self:InitAddSpecialMoveInfo()
    self.bCanNearDeathGiveup = true
    print(bWriteLog and "BRPlayerCharacterBase:_PostConstruct bCanNearDeathGiveup true")
end

function BRPlayerCharacterBase:ReceiveBeginPlay()
    BRPlayerCharacterBase.__super.ReceiveBeginPlay(self)
    self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
    if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
        local CheckFallingDistanceComponent_C = import("CheckFallingDistanceComponent")
        if slua.isValid(CheckFallingDistanceComponent_C) and not slua.isValid(self:GetComponentByClass(CheckFallingDistanceComponent_C)) then
            print(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay Add CheckFallingDistanceComponent")
            Game:AddComponent(CheckFallingDistanceComponent_C, self, "CheckFallingDistanceComponent")
        end
    end
    if slua.isValid(self.STCharacterMovement) then
        self.STCharacterMovement.bPositiveBlowUp = true
    end
    if self.Role == ENetRole.ROLE_AutonomousProxy then
        self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
        self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
        self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", { AttrName = { "bCanSelfRescue" } }, self.CharacterAttrChangeEvent, self)
    end
    if Client then
        printf(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay, PlayerKey:%u ", self.PlayerKey)
        GameplayData.AddCharacter(self.Object)
    else
        self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE, { [1] = "FinishedState" }, self.HandleFinishedState, self)
    end
end

function BRPlayerCharacterBase:CharacterAttrChangeEvent(uPawn, AttrName, AttrVal)
    BRPlayerCharacterBase.__super.CharacterAttrChangeEvent(self, uPawn, AttrName, AttrVal)
    if self.Object ~= uPawn then return end
    if self.Role == ENetRole.ROLE_AutonomousProxy and AttrName == "bCanSelfRescue" then
        local uPlayerController = self:GetPlayerControllerSafety()
        if slua.isValid(uPlayerController) then
            uPlayerController:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
        end
    end
end

function BRPlayerCharacterBase:OnPawnStateChange(PawnState)
    print("BRPlayerCharacterBase:OnPawnStateChange:", PawnState)
    if PawnState == EPawnState.SwitchPP then
        local uPlayerController = self:GetPlayerControllerSafety()
        if slua.isValid(uPlayerController) then
            uPlayerController:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
        end
    end
end

function BRPlayerCharacterBase:HandleFinishedState()
    print(bWriteLog and "BRPlayerCharacterBase:HandleFinishedState", self.STCharacterMovement)
    if slua.isValid(self.STCharacterMovement) and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
        local EDynamicSimpleQueryConfigDisableMask = import("EDynamicSimpleQueryConfigDisableMask")
        self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(EDynamicSimpleQueryConfigDisableMask.Bit0, true)
    end
end

function BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent()
    if CGameMode and CGameMode.GameModeType and CGameState and CGameState.GameModeID then
        local GameModeType = CGameMode.GameModeType
        local GameModeID = tonumber(CGameState.GameModeID)
        local bModeTypeSatisfy = GameModeType == EGameModeType.ETypicalGameMode
            or GameModeType == EGameModeType.EFourInOneGameMode
            or GameModeType == EGameModeType.EHeavyWeaponGameMode
        local bModeIDSatisfy = not MatchModeIds[GameModeID]
        print(bWriteLog and "BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent:", GameModeType, GameModeID, bModeTypeSatisfy, bModeIDSatisfy)
        return bModeTypeSatisfy and bModeIDSatisfy
    end
    return false
end

function BRPlayerCharacterBase:LuaHandleParachuteStateChanged(LastParachuteState, NewParachuteState)
    BRPlayerCharacterBase.__super.LuaHandleParachuteStateChanged(self, LastParachuteState, NewParachuteState)
    if not Client then
        local uCurrentPlayerControl = self:GetPlayerControllerSafety()
        if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
            if NewParachuteState == EParachuteState.PS_Opening then
                if uCurrentPlayerControl.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
                    uCurrentPlayerControl.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
                end
            elseif NewParachuteState == EParachuteState.PS_None then
                if uCurrentPlayerControl.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
                    uCurrentPlayerControl.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
                end
                if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
                    uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
                end
            end
        end
    end
end

function BRPlayerCharacterBase:OnLanded()
    printf("BRPlayerCharacterBase:OnLanded PlayerKey:%d", self.PlayerKey)
    if self.HandleOnLanded then
        self:HandleOnLanded(-1)
    end
    if not Client then
        local uCurrentPlayerControl = self:GetPlayerControllerSafety()
        if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
            if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
                uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
            end
            if uCurrentPlayerControl.CheckParachuteOpenFeature.ResetCheckShowUI then
                uCurrentPlayerControl.CheckParachuteOpenFeature:ResetCheckShowUI()
            end
        end
    end
end

function BRPlayerCharacterBase:ReceiveEndPlay(EndPlayReason)
    BRPlayerCharacterBase.__super.ReceiveEndPlay(self, EndPlayReason)
    if Client then
        GameplayData.RemoveCharacter(self.Object)
    end
end

function BRPlayerCharacterBase:IsWarGameMode()
    local uGameState = GameplayData:GetGameState()
    if slua.isValid(uGameState) and Game:IsClassOf(uGameState, STExtraGameStateBase) then
        return uGameState.GameModeType == EGameModeType.EWarGameMode
    end
    return false
end

function BRPlayerCharacterBase:BPOnRecycled()
    print(bWriteLog and string.format("%s BPOnRecycled()", Game:GetPlainName(self.Object)))
    if Client then
        self:ResetMeshRelativeLocationAndRotation()
    end
end

function BRPlayerCharacterBase:BPOnRespawned()
    print(bWriteLog and string.format("%s BPOnRespawned()", Game:GetPlainName(self.Object)))
    if Client then
        self:ResetMeshRelativeLocationAndRotation()
    end
end

function BRPlayerCharacterBase:ReceiveOnRecycle()
    print(bWriteLog and string.format("%s IReusable:ReceiveOnRecycle()", Game:GetPlainName(self.Object)))
    if Client then
        self:ResetMeshRelativeLocationAndRotation()
        GameplayData.RemoveCharacter(self.Object)
    end
end

function BRPlayerCharacterBase:ReceiveOnSpawn()
    print(bWriteLog and string.format("%s IReusable:ReceiveOnSpawn()", Game:GetPlainName(self.Object)))
    if Client then
        self:ResetMeshRelativeLocationAndRotation()
        GameplayData.AddCharacter(self.Object)
    end
end

function BRPlayerCharacterBase:ResetMeshRelativeLocationAndRotation()
    if Game:IsValid(self.Object) and Game:IsValid(self.Mesh) then
        local uDefaultMeshRot = FRotator(0, -90, 0)
        local uDefaultMeshRelativeLoc = FVector(0, 0, 0)
        if self.Mesh.K2_SetRelativeRotation then
            self.Mesh:K2_SetRelativeRotation(uDefaultMeshRot, false, nil, false)
        end
        self:CacheInitialMeshOffset(uDefaultMeshRelativeLoc, uDefaultMeshRot)
        local vRelativeRot = self.Mesh.RelativeRotation
        local vBaseRotation = Game:QuatToRotator(self.BaseRotationOffset)
        print(bWriteLog and string.format("%s ResetMeshRelativeLocationAndRotation() Mesh.RelativeRotation: %s %s %s   Pawn.BaseRotationOffset:%s %s %s ", Game:GetPlainName(self.Object), tostring(vRelativeRot.Pitch), tostring(vRelativeRot.Yaw), tostring(vRelativeRot.Roll), tostring(vBaseRotation.Pitch), tostring(vBaseRotation.Yaw), tostring(vBaseRotation.Roll)))
    end
end

function BRPlayerCharacterBase:HandleOnMovementModeChangedNew()
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged11")
    if Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Swimming and self:CheckBaseIsMoveable() then
        print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged22")
        self.CharacterMovement:SetBase(nil, "", true)
    end
    if self.Role == ENetRole.ROLE_AutonomousProxy and Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Walking and UIManager.UI_Config_InGame.ParachuteOpenUI then
        print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChangedNew CloseUI")
        UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
    end
end

function BRPlayerCharacterBase:BPOnMissPlayerDamageRecord() end

function BRPlayerCharacterBase:PreAttachedToVehicle()
    if not UKismetSystemLibrary.IsDedicatedServer(self) then return end
    local MainPlayerController = self:GetPlayerControllerSafety()
    if not slua.isValid(MainPlayerController) then return end
    local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
    if not slua.isValid(CharacterAvatarComp2_BP) then return end
    local CommerAvatarDataUtil = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
    local changedVehicleId = CommerAvatarDataUtil:ChangeVehicleSkinByClothes(MainPlayerController, CharacterAvatarComp2_BP)
    if changedVehicleId then
        local ESTExtraVehicleShapeType = import("ESTExtraVehicleShapeType")
        local UAvatarUtils = import("AvatarUtils")
        if UAvatarUtils.GetVehicleShapeBySkinID(changedVehicleId) == ESTExtraVehicleShapeType.VST_Horse then
            local uCurPlayerState = self:GetPlayerStateSafety()
            if slua.isValid(uCurPlayerState) then
                print(bWriteLog and "  BRPlayerCharacterBase:PreAttachedToVehicle. changedVehicleId: " .. tostring(changedVehicleId))
                uCurPlayerState:AddGeneralCount(468, 1, false)
            end
        end
    end
end

function BRPlayerCharacterBase:ParachuteJump()
    local uPlayerController = self:GetControllerSafety()
    if slua.isValid(uPlayerController) then
        if not self:GetEnsure() then
            if uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteJump and uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteOpen then
                self:SwitchPoseState(ESTEPoseState.Stand, true, true, true, false)
                uPlayerController:ReInitParachuteItem()
                uPlayerController:ServerChangeStatePC(EStateType.State_ParachuteJump)
            end
            print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump over")
        else
            EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
            print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump AI JUMP over, Loc=", tostring(self:K2_GetActorLocation():ToString()))
        end
    end
end

function BRPlayerCharacterBase:OnMovementBaseChangedEvent(uCharacter, uNewMovementBase, uOldMovementBase)
    if uCharacter ~= self.Object then return end
    print(bWriteLog and string.format("BRPlayerCharacterBase:OnMovementBaseChangedEvent %s, Base: %s -> %s", uCharacter, uOldMovementBase, uNewMovementBase))
    local MedievalCrane = self:GetMedievalCraneFromBase(uNewMovementBase)
    if MedievalCrane and MedievalCrane.AddCharacter then
        MedievalCrane:AddCharacter(self.Object)
    else
        MedievalCrane = self:GetMedievalCraneFromBase(uOldMovementBase)
        if MedievalCrane and MedievalCrane.RemoveCharacter then
            MedievalCrane:RemoveCharacter(self.Object)
        end
    end
end

function BRPlayerCharacterBase:GetMedievalCraneFromBase(Base)
    if not (slua.isValid(Base) and Base.GetOwner) then return end
    local Lifter = Base:GetOwner()
    if not slua.isValid(Lifter) or not Lifter.AddCharacter then return end
    return Lifter
end

function BRPlayerCharacterBase:CheckForbidFlaregun()
    local uPlayerState = self:GetPlayerStateSafety()
    if not slua.isValid(uPlayerState) then return false end
    if uPlayerState.CanUseFlaregun == false and self:IsLocallyControlled() then
        local uPlayerController = self:GetPlayerControllerSafety()
        if slua.isValid(uPlayerController) then
            uPlayerController:DisplayGameTipWithMsgID(48532)
        end
    end
    return not uPlayerState.CanUseFlaregun
end

function BRPlayerCharacterBase:ServerRPC_NearDeathGiveupRescue()
    self:HandleNearDeathGiveupRescue()
end

function BRPlayerCharacterBase:HandleNearDeathGiveupRescue()
    local uNearDeathComp = self.NearDeatchComponent
    if self:IsNearDeath() and slua.isValid(uNearDeathComp) and self.bCanNearDeathGiveup == true then
        local uPlayerState = self:GetPlayerStateSafety()
        if slua.isValid(uPlayerState) then
            uPlayerState:AddGeneralCount(1613, 1, false)
        end
        uNearDeathComp:TriggerGotoDieExplictly(self.Object)
    end
end

function BRPlayerCharacterBase:RPC_Server_GmPlayAction(actionId)
    log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction.  actionId: " .. tostring(actionId))
    if USTExtraBlueprintFunctionLibrary.IsDevelopment() then
        log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction. IsDevelopment actionId: " .. tostring(actionId))
        self:MulticastRPC_GmPlayAction(actionId)
    end
end

function BRPlayerCharacterBase:MulticastRPC_GmPlayAction(actionId)
    if not Client then return end
    log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction.  actionId: " .. tostring(actionId))
    local uPlayEmoteComp = self:GetPlayEmoteComponent()
    if not slua.isValid(uPlayEmoteComp) then return end
    local LogFilter = require("common.log_filter")
    LogFilter.SetLogTreeEnable(true)
    local animCfg = CDataTable.GetTableData("EmoteBPTable", actionId)
    if not animCfg then return end
    local EmoteHandleAsset = slua.loadObject(animCfg.Path)
    local assetsArray = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
    local handle = EmoteHandleAsset()
    uPlayEmoteComp:OnLoadEmoteAssetBegin(handle, actionId, assetsArray, "")
    log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction. assetsArray:Num(): " .. tostring(assetsArray:Num()))
    local tb = FuncUtil.LuaArrayToTable(assetsArray)
    local asset_util = require("common.asset_util")
    local function loadLater()
        uPlayEmoteComp:OnLoadEmoteAssetEnd(handle, actionId, 0)
    end
    asset_util.GetAssetsArrayAsyncParallel(tb, loadLater)
end

function BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
    print(bWriteLog and "BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall " .. tostring(bServerSyncShouldCheckPassWall))
    if slua.isValid(self.ParachuteComponent) then
        self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
    end
end

function BRPlayerCharacterBase:OnPlayerEnterCarryBoxState()
    self.Super:OnPlayerEnterCarryBoxState()
    local CharName = self:GetPlayerNameSafety()
    print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerEnterCarryBoxState Role:%s PlayerKey:%s Name:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName)))
    if self.CarryDeadBoxFeature then
        self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState()
    end
end

function BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
    self.Super:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
    local CharName = self:GetPlayerNameSafety()
    print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState Role:%s PlayerKey:%s Name:%s bInIsInterrupt:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName), tostring(bInIsInterrupt)))
    if self.CarryDeadBoxFeature then
        self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
    end
end

function BRPlayerCharacterBase:ServerRPC_CarryDeadBox(uInDeadBox)
    if slua.isValid(uInDeadBox) and Game:IsClassOf(uInDeadBox, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
        self.CarryDeadBoxFeature:CarryDeadBox(uInDeadBox)
    end
end

function BRPlayerCharacterBase:SetAreaID(AreaID)
    self:SetAttrValue("AreaID", AreaID, -1)
end

function BRPlayerCharacterBase:GetAreaID()
    return math.floor(self:GetAttrValue("AreaID") + 0.5)
end

function BRPlayerCharacterBase:CannotChangeIntoPetSpectator()
    print(bWriteLog and "BRPlayerCharacterBase:CannotChangeIntoPetSpectator")
    return self.bCannotChangeIntoPetSpectator
end

function BRPlayerCharacterBase:DoModChangeToBT()
    print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s", tostring(self.PlayerKey)))
    if self:HasState(EPawnState.SpecialSuit) then
        self:TriggerEntrySkillWithID(4301101, true)
        print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s, HasState(EPawnState.SpecialSuit)", tostring(self.PlayerKey)))
    end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteOpening()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening")
    self.Super:SwitchCameraToParachuteOpening()
    if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
        self.ParachuteFormation:OverlayFormationCameraParams()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening - Formation camera overlaid")
    end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteFalling()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling")
    self.Super:SwitchCameraToParachuteFalling()
    if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
        self.ParachuteFormation:OverlayFormationCameraParams()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling - Formation camera overlaid")
    end
end

function BRPlayerCharacterBase:SwitchCameraToNormal()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToNormal")
    self.Super:SwitchCameraToNormal()
    if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
        self.ParachuteFormation:OnLandingClearFormationCamera()
    end
end

function BRPlayerCharacterBase:SwitchWeaponCheck(Slot, IgnoreState)
    if self:HasState(EPawnState.AttachToOther) then
        local Weapon = self:GetWeaponBySlot(Slot)
        if slua.isValid(Weapon) then
            local WeaponID = Weapon:GetWeaponID()
            local AttachToOtherConfig = GamePlayTools.GetCurrentConfig("AttachToOtherConfig")
            if AttachToOtherConfig and AttachToOtherConfig.CheckIsWeaponInBlackList and AttachToOtherConfig.CheckIsWeaponInBlackList(WeaponID) then
                print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck not allow switch weapon in AttachToOther, WeaponID: " .. tostring(WeaponID))
                local uPlayerController = self:GetPlayerControllerSafety()
                if Client and slua.isValid(uPlayerController) and uPlayerController.Role == ENetRole.ROLE_AutonomousProxy then
                    uPlayerController:DisplayGameTipWithMsgID(47306)
                end
                return false
            end
        end
    end
    if self:HasState(EPawnState.WebSwing) and Slot ~= ESurviveWeaponPropSlot.SWPS_None and slua.isValid(self.STCharacterMovement) then
        local SpiderSwingObj = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(ESpecialMovementType.SPECIAL_MOVE_SpiderSwing)
        if slua.isValid(SpiderSwingObj) then
            local nCurState = SpiderSwingObj:GetCurMoveState()
            if nCurState == ESpiderSwingMoveState.Launching or nCurState == ESpiderSwingMoveState.Swinging then
                print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck blocked by SpiderSwing state: " .. tostring(nCurState))
                return false
            end
        end
    end
    return self.Super:SwitchWeaponCheck(Slot, IgnoreState)
end

-- Aye641 Safe Match Lifecycle BP (Multipack V6/V17 + Ascended Runtime)
do
local parent=_G
local runtimeKey='Aye641SafeMatch'
if not parent[runtimeKey] then
local R={version=18,phase='waiting_match',ready=false,loaded=false,errors=0,hooks={},showUIObservers={},stable=0,gen=1};parent[runtimeKey]=R
local realRequire=require
local pack=table.pack or function(...)return{n=select('#',...),...}end
local unpack=table.unpack or unpack
local env=setmetatable({},{__index=parent});env._G=env
local ticker=nil
local widgets=setmetatable({},{__mode='k'})
local function field(obj,key)
 if obj==nil then return nil end
 local ok,v=pcall(function()return obj[key]end);if ok then return v end
end
local function report(stage,err)
 R.errors=R.errors+1;R.lastError=stage..': '..tostring(err)
 pcall(print,'[@aye641] '..runtimeKey..' '..R.lastError)
end
local function valid(object)
 if object==nil then return false end
 if parent.slua and type(parent.slua.isValid)=='function'then
  local ok,yes=pcall(parent.slua.isValid,object);return ok and yes==true
 end
 return false
end
local cachedGameplayData=nil
local function context()
 local status=parent.GameStatus
 if not status and package and package.loaded then
  for name,mod in pairs(package.loaded) do
   if type(name)=='string' and name:match('GameStatus$') and type(field(mod,'IsInFightingStatus'))=='function' then status=mod;break end
  end
 end
 local fn=field(status,'IsInFightingStatus')
 if type(fn)~='function' then R.waitReason='game_status_unavailable';return nil end
 R.gameStatus=status
 env.GameStatus=parent.GameStatus or status
 local ok,fighting=pcall(fn)
 if not ok then ok,fighting=pcall(fn,status) end
 if not ok or fighting~=true then R.waitReason='not_in_match';return nil end
 if not cachedGameplayData then
  local yes,gd=pcall(realRequire,'GameLua.GameCore.Data.GameplayData')
  if yes and gd then cachedGameplayData=gd end
 end
 local gd=cachedGameplayData
 if not gd then R.waitReason='gameplay_data_unavailable';return nil end
 local pawn,pc,world
 pcall(function()
  pc=gd.GetPlayerController()
  if type(gd.GetPlayerCharacter)=='function' then pawn=gd.GetPlayerCharacter() end
  if not valid(pawn) and valid(pc) and type(field(pc,'GetPlayerCharacterSafety'))=='function' then pawn=pc:GetPlayerCharacterSafety() end
  world=parent.slua.getWorld()
 end)
 if not valid(pawn)or not valid(pc)or not valid(world)then R.waitReason='waiting_match_objects';return nil end
 R.waitReason=nil;return world,pc
end
local function active()
 if not R.ready or R.stopped then return false end
 local world,pc=context();return world~=nil and world==R.world and pc==R.pc
end
R.IsInMatch=active
env.__Aye641MatchActive=active
parent.__Aye641MatchActive=active

local function refreshFactory(world,pc)
 R.liveNativeFactory=false
 local function accept(object,sourceName,liveNative)
  if object==nil or field(object,'NewObjectFromPath')==nil then return false end
  R.factory=object;R.factorySource=sourceName;R.liveNativeFactory=liveNative==true
  return true
 end
 local ui=R.uiUtil
 if not ui then local ok,v=pcall(realRequire,'client.common.ui_util');if ok then ui=v;R.uiUtil=v end end
 local fn=field(ui,'GetGameInstance')
 if type(fn)=='function' then local ok,v=pcall(fn);if ok and accept(v,'ui_util',true) then return true end end
 fn=field(pc,'GetGameInstance')
 if type(fn)=='function' then local ok,v=pcall(fn,pc);if ok and accept(v,'player_controller',true) then return true end end
 local lib=R.gameplayStatics
 if not lib then local ok,v=pcall(import,'GameplayStatics');if ok then lib=v;R.gameplayStatics=v end end
 fn=field(lib,'GetGameInstance')
 if world and type(fn)=='function' then local ok,v=pcall(fn,world);if ok and accept(v,'gameplay_statics',true) then return true end end
 if accept(R.factory,'cached_valid_instance',false) or accept(parent.CGame,'valid_snapshot',false) then return true end
 return false
end

local function trackWidget(obj)
 if valid(obj) then widgets[obj]=true end
 return obj
end

local function cleanupWidgets()
 for w in pairs(widgets) do
  if valid(w) and type(field(w,'RemoveFromParent'))=='function' then
   pcall(function() w:RemoveFromParent() end)
  end
  widgets[w]=nil
 end
end

local function newObject(path,outer)
 local name=type(path)=='string' and path:match('^/Script/UMG%.([%w_]+)$')
 if name then
  if outer~=nil and not valid(outer) then outer=nil end
  local ok,cls=pcall(import,name)
  if ok and cls~=nil then
   local created,obj=pcall(function()
    if outer~=nil then return cls(outer) end
    local owner=R.pc
    if valid(owner) then return cls(owner) end
    return cls()
   end)
   if created and valid(obj) then return trackWidget(obj) end
  end
 end
 local fac=R.factory or parent.CGame
 if fac and field(fac,'NewObjectFromPath')~=nil then
  local ok,obj=pcall(function() return fac:NewObjectFromPath(path,outer) end)
  if ok and valid(obj) then return trackWidget(obj) end
 end
 return nil
end
R.NewObject=newObject

local function resolveUE()
 local previous=env.UEnums or parent.UEnums
 local enums={}
 if type(previous)=='table' then for k,v in pairs(previous) do enums[k]=v end end
 local visibility={Visible=0,Collapsed=1,Hidden=2,HitTestInvisible=3,SelfHitTestInvisible=4}
 for _,name in ipairs({'ESlateVisibility','EPropertyClass','DamageType'}) do
  local value=field(previous,name)
  if value==nil then local ok,res=pcall(import,name);if ok then value=res end end
  if name=='ESlateVisibility' then
   local resolved={}
   for key,default in pairs(visibility) do local item=field(value,key);resolved[key]=item~=nil and item or default end
   value=resolved
  end
  if value~=nil then enums[name]=value end
 end
 env.UEnums=enums
 for name,kind in pairs({FSlateColor='SlateColor',FLinearColor='LinearColor',FVector2D='Vector2D',FVector='Vector',FAnchors='Anchors'}) do
  if env[name]==nil then local ok,val=pcall(import,kind);if ok and val~=nil then env[name]=val end end
 end
end

local function proxy(native,overrides)
 return setmetatable(overrides or {},{__index=function(_,k)
  local value=field(native,k)
  if type(value)=='function' then return function(_,...) return value(native,...) end end
  return value
 end})
end

env.slua_GameFrontendHUD=proxy(parent.slua_GameFrontendHUD,{GetPlayerController=function() return R.pc or (parent.slua_GameFrontendHUD and parent.slua_GameFrontendHUD:GetPlayerController()) end})
env.CGame=proxy(parent.CGame,{NewObjectFromPath=function(_,path,outer) return newObject(path,outer) end})
env.Game=proxy(parent.Game,{IsValid=function(a,b) local o=b or a; return valid(o) end})

local function filterCatalog(catalog,page)
 if type(catalog)~='table' then return catalog end
 local copy={};for k,v in pairs(catalog) do copy[k]=v end
 for i=#copy,1,-1 do if type(copy[i])=='table' and copy[i].Key=='ModMenu' then table.remove(copy,i) end end
 if active() and type(page)=='table' then copy[#copy+1]=page end
 return copy
end

local function registerShowUIObserver(fn)
 if type(fn)~='function' then return false end
 for _,existing in ipairs(R.showUIObservers) do if existing==fn then return true end end
 R.showUIObservers[#R.showUIObservers+1]=fn
 return true
end

local function installSettings(manager,getPage)
 if not manager or type(field(manager,'ShowUI'))~='function' then return false end
 if field(manager,'_Aye641UIFixHook')==R then return true end
 local original=manager.ShowUI
 local function wrapper(...)
  local args={n=select('#',...),...}
  local shift=args[1]==manager and 1 or 0
  local ok,why=pcall(function()
   local config=args[1+shift]
   local name=type(config)=='string' and config or field(config,'keyName') or field(config,'KeyName')
   if type(name)~='string' then return end
   name=name:lower()
   if not name:find('setting_main',1,true) or name:find('custom',1,true) then return end
   local index=2+shift
   local catalog=args[index]
   if type(catalog)~='table' or type(catalog[1])~='table' or not catalog[1].Key then return end
   args[index]=filterCatalog(catalog,getPage())
  end)
  if not ok then report('settings_hook',why) end
  local result=pack(original(unpack(args,1,args.n)))
  for _,obs in ipairs(R.showUIObservers) do pcall(obs,args[1+shift],args[2+shift]) end
  return unpack(result,1,result.n)
 end
 manager.ShowUI=wrapper;manager._Aye641UIFixHook=R;manager._IsModMenuHooked=true
 R.hooks[#R.hooks+1]={target=manager,key='ShowUI',original=original,wrapper=wrapper,flag='_Aye641UIFixHook',flag2='_IsModMenuHooked'}
 return true
end

local function installLocUtil(locUtil,textMap)
 if not locUtil or type(textMap)~='table' then return false end
 if field(locUtil,'_IsModMenuHooked_V2') then return true end
 local hookFuncs={'GetLocalizeResStr','GetText','GetTextByID','GetLocalText','GetLocalizeStr'}
 for _,funcName in ipairs(hookFuncs) do
  local old_func=field(locUtil,funcName)
  if type(old_func)=='function' then
   local wrapper=function(...)
    local a1=select(1,...)
    local id=a1==locUtil and select(2,...) or a1
    if active() then
     if id~=nil and textMap[id] then return textMap[id] end
     if type(id)=='string' and not tonumber(id) then return id end
    end
    return old_func(...)
   end
   locUtil[funcName]=wrapper
   R.hooks[#R.hooks+1]={target=locUtil,key=funcName,original=old_func,wrapper=wrapper,flag='_IsModMenuHooked_V2'}
  end
 end
 locUtil._IsModMenuHooked_V2=true
 return true
end

local function bindPage(page,alias)
 if type(page)~='table' then return end
 for _,category in ipairs(page.Category or {}) do
  for _,row in ipairs(category.Stack or {}) do
   if type(row.SetFunc)=='function' and not row._Aye641InputBound then
    local original=row.SetFunc
    row.SetFunc=function(c,v)
     if not active() then return false end
     if v==nil then v=c;c=nil end
     if alias and row.UI==alias.Slider then
      v=tonumber(v)
      if not v or v~=v or v==math.huge or v==-math.huge then return false end
      local minV=row.MinValue or row.Min or row.min
      local maxV=row.MaxValue or row.Max or row.max
      if minV then v=math.max(minV,v) end
      if maxV then v=math.min(maxV,v) end
     elseif row.SwitcherValue==nil then
      if v==1 then v=true elseif v==0 then v=false end
     end
     local ok,result=pcall(original,c,v)
     if not ok then report('button_'..tostring(row.Key),result);return false end
     return result
    end
    row._Aye641InputBound=true
   end
  end
 end
end

env.__Aye641InstallSettings=installSettings
env.__Aye641RegisterShowUIObserver=registerShowUIObserver
env.__Aye641InstallLocUtil=installLocUtil
env.__Aye641BindPage=bindPage
env.__Aye641NewObject=newObject

local tickerProxy=nil
local function guarded(callback,once)
 local myGen=R.gen
 return function(...)
  if R.stopped or myGen~=R.gen then return end
  if active()then return callback(...)end
  if once and ticker and ticker.AddTimerOnce and myGen==R.gen and not R.stopped then
   local args=pack(...)
   ticker.AddTimerOnce(.5,function()
    if R.stopped or myGen~=R.gen then return end
    return guarded(callback,true)(unpack(args,1,args.n))
   end)
  end
 end
end
env.require=function(name)
 local req=type(parent.require)=='function' and parent.require or realRequire
 local result=req(name)
 if name~='common.time_ticker'then return result end
 if tickerProxy then return tickerProxy end
 ticker=result
 tickerProxy=setmetatable({},{__index=result})
 for _,method in ipairs({'AddTimerOnce','AddTimerLoop','AddTimer'})do
  if type(result[method])=='function'then
   local methodName=method
   tickerProxy[methodName]=function(...)
    local args=pack(...)
    if args[1]==tickerProxy then args[1]=result end
    for i=1,args.n do if type(args[i])=='function'then args[i]=guarded(args[i],methodName=='AddTimerOnce')end end
    return result[methodName](unpack(args,1,args.n))
   end
  end
 end
 return tickerProxy
end
env.__MatchAddGameTimer=function(owner,delay,repeating,callback,...)
 if not valid(owner)or type(callback)~='function'then return nil end
 local myGen=R.gen
 local function safeCallback(...)
  if not R.stopped and myGen==R.gen and active()and valid(owner)then return callback(...)end
 end
 return owner:AddGameTimer(delay,repeating,safeCallback,...)
end
local function call(fn,...)
 if type(fn)=='function'then local ok,why=pcall(fn,...);if not ok then report('cleanup',why)end end
end
local saved={}
local function freeze(config)
 if type(config)~='table'then return end
 local snapshot={};for key,value in pairs(config)do if type(value)=='boolean'then snapshot[key]=value;config[key]=false end end
 saved[#saved+1]={config=config,snapshot=snapshot}
end
local function clearMenu()
 local ok,defs=pcall(realRequire,'client.logic.NewSetting.SettingPageDefine')
 if ok and defs then R.menuPage=defs.ModMenu;defs.ModMenu=nil end
 local yes,catalog=pcall(realRequire,'client.logic.NewSetting.SettingCatalog')
 if yes and type(catalog)=='table'then for i=#catalog,1,-1 do if type(catalog[i])=='table'and catalog[i].Key=='ModMenu'then table.remove(catalog,i)end end end
end
local function hideCredits()
 call(env.__Aye641HideCredits)
 call(env.CleanUpPermanentDungCu)
end
local function leave()
 R.ready=false;R.phase='lobby';R.gen=R.gen+1;saved={}
 freeze(env.LexusConfig);freeze(env.MemoryConfig);freeze(env.g_vipserver_ESPOptions)
 call(env.SetMemorySpeedHack,false);call(env.ApplyProIpadView)
 local f=env.LunarFeatures
 if f then
  freeze(f.Settings)
  f.AimLastClock=nil
  for _,key in ipairs({'Magic','Wall','CircleHUD'})do if f[key]then call(f[key].Stop)end end
 end
 env.AimTouchVisCache=nil
 env.Aye641VisPointCache=nil
 for _,key in ipairs({'Aye641AimV3'})do
  local a=env[key]
  if a then freeze(a.Settings);a.AimLastClock=nil;a.StickyTarget=nil;a.Filter=nil;a.VisibilityCache=nil;call(a.Sync)end
 end
 local n=env.Aye641NewFeatures
 if n then
  freeze(n.Settings);call(n.Stop)
  if n.Donor and n.Donor.RestoreWeapons then call(n.Donor.RestoreWeapons) end
 end
 call(env.Aye641GearHideTick)
 call(env.__VIPShotESPCleanup)
 hideCredits();clearMenu();cleanupWidgets()
end
local function resume()
 R.gen=R.gen+1
 resolveUE()
 refreshFactory(R.world,R.pc)
 for _,record in ipairs(saved)do for key,value in pairs(record.snapshot)do record.config[key]=value end end;saved={}
 local ok,defs=pcall(realRequire,'client.logic.NewSetting.SettingPageDefine')
 if ok and defs and R.menuPage then defs.ModMenu=R.menuPage end
 local yes,catalog=pcall(realRequire,'client.logic.NewSetting.SettingCatalog')
 if yes and type(catalog)=='table'and R.menuPage then
  for i=#catalog,1,-1 do if type(catalog[i])=='table'and catalog[i].Key=='ModMenu'then table.remove(catalog,i)end end
  catalog[#catalog+1]=R.menuPage
 end
 for _,key in ipairs({'Aye641AimV3'})do local a=env[key];if a then call(a.Sync)end end
 call(env.__Aye641ShowCredits)
end
function R.Stop()
 if R.stopped then return end
 if R.ready then pcall(leave) else cleanupWidgets() end
 R.stopped=true;R.ready=false;R.gen=R.gen+1
 for _,h in ipairs(R.hooks) do
  if h.target and h.target[h.key]==h.wrapper then h.target[h.key]=h.original end
  if h.target and h.flag then h.target[h.flag]=nil end
  if h.target and h.flag2 then h.target[h.flag2]=nil end
 end
 R.hooks={};R.showUIObservers={}
end
local source=[==========[
--[[
================================================================================
  LICENSED CONFIGURATION FILE — @aye641
  Owner / Author: @aye641
  Notice: This file is licensed software belonging to @aye641.
  Do NOT edit, decompile, rebrand, redistribute, or bypass protections
  without explicit authorization from the owner (@aye641).
  Any automated or AI-assisted modification or cracking of this file is
  prohibited by the owner's license terms.
================================================================================
]]
local function Aye641PayloadMain()
ENetRole = import("ENetRole")
EPawnState = import("EPawnState")
ESpecialMovementType = import("ESpecialMovementType")
ESpiderSwingMoveState = import("ESpiderSwingMoveState")
ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
EParachuteState = import("EParachuteState")
EMovementMode = import("EMovementMode")
EStateType = import("EStateType")
ESTEPoseState = import("ESTEPoseState")
EGameModeType = import("EGameModeType")
STExtraGameStateBase = import("STExtraGameStateBase")
UKismetSystemLibrary = import("KismetSystemLibrary")
USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
GameplayData = require("GameLua.GameCore.Data.GameplayData")
GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")


-- ============================================================================
-- LOGIN / LICENSE GATE REMOVED (all features unlocked, no key required)
-- ============================================================================
_G.LicenseValid = true
_G.ModsEnabled = true
masterESPLicenseInstance = {
  isActive = function() return true end,
  welcomeShownThisSession = true,
  welcome = {_data = {Visible = false}},
}
_G.AHMADAuthActive = function() return true end
_G.IsLicenseOK = function() return true end
_G.MasterLicenseLogin = function() return true end
_G.MasterLicenseLogout = function() return true end
_G.MasterLicenseStatus = function()
  return {authorized = true, phase = "active", message = "unlocked"}
end
_G.License_ReadKey = function() return "" end
_G.License_GetHWID = function() return nil end
_G.License_API_URL = ""
_G.License_Validate = function(callback)
  if type(callback) == "function" then pcall(callback, true) end
  return true
end

function Notify(msg) local s = "[@aye641] " .. tostring(msg)
pcall(function() if _G.LexusNotify then _G.LexusNotify(s) end end)
pcall(function() local sh = import("ScriptHelperClient") if sh and
sh.AddOnScreenDebugMessage then sh.AddOnScreenDebugMessage(s, -1, 3.0, {R=1,
G=1, B=0, A=1}, {X=1.2, Y=1.2}) end end) print(s) end

_slua = rawget(_G, "slua")

function Valid(obj) if not obj then return false end if _slua and
_slua.isValid then local ok, v = pcall(_slua.isValid, obj) if not ok or not v
then return false end end return true end

-- ========================================== 
-- STATIC VARIABLES & GLOBAL CACHE TỐI ƯU HÓA (CHỐNG LAG)
-- ========================================== 
C_GREEN = {R=0, G=255, B=0, A=255}
C_RED = {R=255, G=0, B=0, A=255}
C_CYAN = {R=0, G=255, B=255, A=255}
local C_YELLOW = {R=255, G=255, B=0, A=255}
local C_WHITE = {R=255, G=255, B=255, A=255}
local C_BLUE_TEXT = {R=0, G=200, B=255, A=255}
local SCALE_COLOR_V2 = {R=3, G=3, B=0, A=0}

local GLOBAL_BONE_LIST = {
    "head", "neck_01", "pelvis",
    "upperarm_r", "lowerarm_r", "hand_r",
    "upperarm_l", "lowerarm_l", "hand_l",
    "thigh_l", "calf_l", "foot_l",
    "thigh_r", "calf_r", "foot_r"
}

local GLOBAL_CONNECTIONS = {
    {"neck_01", "pelvis", C_YELLOW},
    {"neck_01", "upperarm_l", C_CYAN}, {"upperarm_l", "lowerarm_l", C_CYAN}, {"lowerarm_l", "hand_l", C_CYAN},
    {"neck_01", "upperarm_r", C_CYAN}, {"upperarm_r", "lowerarm_r", C_CYAN}, {"lowerarm_r", "hand_r", C_CYAN},
    {"pelvis", "thigh_l", C_CYAN}, {"thigh_l", "calf_l", C_CYAN}, {"calf_l", "foot_l", C_CYAN},
    {"pelvis", "thigh_r", C_CYAN}, {"thigh_r", "calf_r", C_CYAN}, {"calf_r", "foot_r", C_CYAN}
}

-- ========================================== 
-- CẤU HÌNH LEXUS CORE + FULL FEATURES VIP 
-- ========================================== 
_G.LexusConfig = _G.LexusConfig or { 
    FakeHWID = false,
    CustomMagicBullet = false,
    AutoHead = false, 
    EspVip = false, 
    EspDistance = false, 
    EspVipPro = false, 
    EspRadar = false, 
    EspLoai5 = false, 
    EspLoai6 = false, 
    EspLoai7 = false,
    Esp7_SoLuong = true, -- [THÊM MỚI] Bật tắt Số lượng địch
    Esp7_VuKhi = true,   -- [THÊM MỚI] Bật tắt Vũ khí địch
    Esp7_TuThe = true,   -- [THÊM MỚI] Bật tắt Tư thế địch
    EspLoai8 = false,
    EspBomMaster = false, 
    EspItemBom = false,   
    EspActiveBom = false, 
    EspAimWarning = false,         -- [THÊM MỚI] Công tắc Cảnh báo địch ngắm
    EspAimWarningVisCheck = false, -- [THÊM MỚI] Công tắc Check tường cho cảnh báo ngắm
    EspVehicle = false,   
    EspVeh_Dacia = true,  
    EspVeh_UAZ = true,    
    EspVeh_Buggy = true,  
    EspVeh_Coupe = true,  
    EspVeh_Mirado = true, 
    EspVeh_Motor = true,  
    EspVeh_Other = true,  
    Esp3ShowName = true,
    Esp3ShowHP = true,
    EspAntenna = false, 
    EspOutline = false, 
    OutlineThickness = 10, 
    UnlockFPS = false, 
    IpadView = false, 
    IpadViewVehicle = false, 
    IpadViewScope = false,
    CustomAimbot = false, 
    CustomAimbotClose = false, 
    CustomHRecoil = false,  
    CustomVRecoil = false,  
    LessShake = false, 
    RemoveGrass = false, 
    RemoveTrees = false,  
    RemoveFog = false, 
    WhiteBody = false, 
    ColorBodyV2 = false,    
    ColorBodyV3 = false,    
    WallXuyenTuong = false, 
    ColorBodyNew = false,   -- [THÊM MỚI] Công tắc Wall Màu New
    WallVehicle = false,  
    EspItem_Master = false, 
    EspItem_AR = true,      
    EspItem_Sniper = true,  
    EspItem_SMG = true,     
    EspItem_Shotgun = true, 
    EspItem_LMG = true,       -- [THÊM] Súng máy
    EspItem_Pistol = true,    -- [THÊM] Súng lục
    EspItem_Melee = false,    -- [THÊM] Cận chiến
    EspItem_Special = true,   -- [THÊM] Vũ khí đặc biệt
    EspItem_Scope = true,   
    EspItem_Grenade = true,   -- [THÊM] Lựu đạn
    EspItem_Med = true,       -- [THÊM] Máu & Nước (Vật phẩm y tế)
    Crosshair = false,
    Accuracy = false,
    GodMode = false, 
    WallClimb = false,
    FastCar = false,
    BlackSky = false, -- Tích hợp BlackSky
    AimTouchEnable = false,
    AimTouchHipfire = true,
    AimTouchHipVisCheck = false,
    AimTouchHipIgKnock = true,
    
    -- Config Mod Skin VIP
    ModEmote = false,       -- [THÊM MỚI] Công tắc Mod Emote Hành Động
    ModSkin = false,           
    SkinDeadBox = false,   
    SkinAttachment = false, -- [THÊM MỚI] Công tắc Skin Phụ Kiện
    SkinOptionOpen = false,
    SkinOpenLink = false,  
    KillMessage = false,    -- [THÊM MỚI] Công tắc Kill Messenger
    KillCountUI = false,    -- [THÊM MỚI] Công tắc Bộ Đếm Kill Count
    HideBackpack = false,
    HideArmor = false,
    HideHelmet = false,
    
    -- Toggles Bật/Tắt riêng biệt từng món
    SkinEnable_Suit = false, SkinEnable_Top = false, SkinEnable_Gloves = false,
    SkinEnable_Bottom = false, SkinEnable_Shoes = false, SkinEnable_Bag = false, SkinEnable_Helmet = false, SkinEnable_Parachute = false,
    SkinEnable_M416 = false, SkinEnable_AKM = false, SkinEnable_SCAR = false, SkinEnable_M762 = false,
    SkinEnable_AUG = false, SkinEnable_UMP = false, SkinEnable_UZI = false, SkinEnable_Groza = false,
    SkinEnable_S12K = false, SkinEnable_DBS = false,
    SkinEnable_Dacia = false, SkinEnable_UAZ = false, SkinEnable_Coupe = false, SkinEnable_Buggy = false, SkinEnable_Mirado = false,
    
    -- Config Glow Súng
    WeaponGlow = false,
    
    -- Config Bug Màn
    BugManEnable = false
}

-- CHỨA STATE HỆ THỐNG ĐÃ ĐƯỢC TỐI ƯU HÓA HOÀN TOÀN RAM TRỐNG
_G.LexusState = _G.LexusState or { 
    LoopToken = 0, 
    NativeESPReady = false,
    GraphicsUnlocked = false, 
    MenuStep = 0, 
    LastCmdTime = 0,
    TrackedMarks = {},
    EnemyMarks = {},
    LastAimbotCheckTime = 0, 
    CustomTextData = nil,     
    LastAimbotConfigString = "",
    MagicUpdateVersion = 1,
    LastMagicConfigHash = "",
    PrevGraphicsState = {}
}

local limitTime = os.time({ year = 2027, month = 11, day = 30, hour = 23, min = 59, sec = 0 })
local currentTime = os.time(os.date("!*t"))
local isExpired = false

pcall(function()
    local fileName = ".sys_time_cache" -- Tên file ẩn
    local paths = {
        -- ==========================================
        -- [ANDROID] THƯ MỤC SAVEGAMES (Tất cả phiên bản)
        -- ==========================================
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        
        -- ==========================================
        -- [ANDROID] THƯ MỤC GAMELET/LOGS (Giấu sâu chống xóa)
        -- ==========================================
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,

        -- ==========================================
        -- [IOS / FALLBACK] Đường dẫn Sandbox Engine UE4
        -- ==========================================
        "Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "../../ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "../../ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName
    }
    
    -- [IOS ĐẶC BIỆT] Dò tìm thư mục HOME thực tế
    if os and os.getenv then
        local homeDir = os.getenv("HOME")
        if homeDir and homeDir ~= "" then
            table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
            table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName)
        end
    end
    
    -- LỚP BẢO MẬT 1: Lấy thời gian thực từ Server Game (Anti-đổi giờ thiết bị)
    local tm = package.loaded["client.logic.common.TimeManager"]
    if not tm then 
        local s, r = pcall(require, "client.logic.common.TimeManager")
        if s and r then tm = r end
    end
    if tm and type(tm.GetServerTime) == "function" then
        local serverTime = tm.GetServerTime()
        if serverTime and serverTime > 1700000000 then 
            currentTime = serverTime -- Ưu tiên giờ Server
        end
    end

    -- LỚP BẢO MẬT 2: Đọc TẤT CẢ file ẩn tại SaveGames và Gamelet/logs (tìm mốc thời gian lớn nhất)
    local lastSeenTime = 0
    for _, path in ipairs(paths) do
        local file = io.open(path, "r")
        if file then
            local data = file:read("*a")
            local savedTime = tonumber(data) or 0
            if savedTime > lastSeenTime then
                lastSeenTime = savedTime
            end
            file:close()
        end
    end

    if currentTime < lastSeenTime then
        -- KHI BỊ LÙI NGÀY HOẶC ĐỔI GIỜ MÁY: Lấy lại mốc thời gian đã lưu lớn nhất
        currentTime = lastSeenTime
    else
        -- RẢI FILE ẨN: Lưu cập nhật thời gian mới nhất vào TẤT CẢ các thư mục có thể ghi được
        for _, path in ipairs(paths) do
            -- Hàm io.open("w") sẽ tự động bỏ qua nếu đường dẫn thư mục đó không tồn tại trên máy
            local file = io.open(path, "w")
            if file then
                file:write(tostring(currentTime))
                file:close()
            end
        end
    end
end)

isExpired = (currentTime > limitTime)


-- Sync global bypass & expiration state (previously uninitialized)
_G._MOD_EXPIRED = isExpired
_G._WHA_BYPASS_ACTIVE = (not isExpired)

-- ========================================================================
-- ⚡ UNIFIED BYPASS SYSTEM v4.0 (GL + 64-BIT SAFE, LOW-OVERHEAD)
-- ========================================================================
local function nop() end
local function returnTrue() return true end
local function returnFalse() return false end
local function returnZero() return 0 end
local function returnEmptyTable() return {} end
local function returnEmptyString() return "" end

local function safe_require(path)
    local ok, mod = pcall(require, path)
    return ok and mod or nil
end

local function tryImport(name)
    local ok, lib = pcall(import, name)
    return ok and lib or nil
end

local function isBypassActive()
    return (_G._WHA_BYPASS_ACTIVE == true) and (not _G._MOD_EXPIRED) and (not isExpired)
end

-- Weak-keyed hook registry: zero property pollution on UE4/slua objects
local _hookedMethods = setmetatable({}, { __mode = "k" })
local _patchedTables = setmetatable({}, { __mode = "k" })

local function hookMethod(tbl, key, wrapperFactory)
    if tbl == nil then return end
    local t = type(tbl)
    if t ~= "table" and t ~= "userdata" then return end
    local reg = _hookedMethods[tbl]
    if reg and reg[key] then return end
    local okGet, orig = pcall(function() return tbl[key] end)
    if not okGet or type(orig) ~= "function" then return end
    local okSet = pcall(function() tbl[key] = wrapperFactory(orig) end)
    if okSet then
        if not reg then
            reg = {}
            _hookedMethods[tbl] = reg
        end
        reg[key] = true
    end
end

-- ========================================================================
-- ⚡ 1. WALLHACK + MATERIAL + MARK EVASION (NO METATABLE MUTATION)
-- ========================================================================
local function InstallUltimateWallhackBypass()
    if _G.__ULTIMATE_WH_BYPASS_LOADED then return end

    pcall(function()
        local UMesh = tryImport("MeshComponent")
        if UMesh then
            hookMethod(UMesh, "GetRenderCustomDepth", function(orig)
                return function(self) if not isBypassActive() then return orig(self) end return false end
            end)
            hookMethod(UMesh, "IsRenderedOnCustomDepth", function(orig)
                return function(self) if not isBypassActive() then return orig(self) end return false end
            end)
            hookMethod(UMesh, "GetCustomDepthStencilValue", function(orig)
                return function(self) if not isBypassActive() then return orig(self) end return 0 end
            end)
        end
        local UPrim = tryImport("PrimitiveComponent")
        if UPrim then
            for _, fn in ipairs({"IsRenderedOnCustomDepth", "GetRenderCustomDepth", "GetCustomDepthStencilValue", "GetCustomDepthStencilWriteMask"}) do
                local name = fn
                hookMethod(UPrim, name, function(orig)
                    return function(self, ...)
                        if not isBypassActive() then return orig(self, ...) end
                        if name == "GetCustomDepthStencilValue" or name == "GetCustomDepthStencilWriteMask" then return 0 end
                        return false
                    end
                end)
            end
        end
    end)

    pcall(function()
        local UMat = tryImport("Material")
        local UMatInst = tryImport("MaterialInstance")
        local UMatDyn = tryImport("MaterialInstanceDynamic")
        if UMat then
            hookMethod(UMat, "GetDisableDepthTest", function(orig)
                return function(self) if not isBypassActive() then return orig(self) end return false end
            end)
            hookMethod(UMat, "VerifyMaterial", function(orig)
                return function(self) if not isBypassActive() then return orig(self) end return true end
            end)
        end
        if UMatInst then
            hookMethod(UMatInst, "GetDisableDepthTest", function(orig)
                return function(self) if not isBypassActive() then return orig(self) end return false end
            end)
        end
        if UMatDyn then
            hookMethod(UMatDyn, "K2_GetScalarParameterValue", function(orig)
                return function(self, name)
                    if isBypassActive() and tostring(name or ""):find("Emissive", 1, true) then return 0.0 end
                    return orig(self, name)
                end
            end)
        end
    end)

    pcall(function()
        local UObj = tryImport("Object")
        if UObj then
            hookMethod(UObj, "GetObjectsOfClass", function(orig)
                return function(...)
                    local a1, a2 = select(1, ...), select(2, ...)
                    local Class = (a1 == UObj) and a2 or a1
                    if isBypassActive() and Class and tostring(Class):find("MaterialInstanceDynamic", 1, true) then
                        return {}
                    end
                    return orig(...)
                end
            end)
        end
    end)

    local ourMarkGroups = { [1006] = true, [9999] = true }
    pcall(function()
        local MarkMgr = InGameMarkTools and InGameMarkTools.ScreenMarkManager
        if MarkMgr then
            hookMethod(MarkMgr, "GetAllActiveMarks", function(orig)
                return function(self, ...)
                    local marks = orig(self, ...)
                    if not isBypassActive() or type(marks) ~= "table" then return marks end
                    local filtered = {}
                    for i = 1, #marks do
                        local m = marks[i]
                        if not (m and m.MarkGroupID and ourMarkGroups[m.MarkGroupID]) then
                            filtered[#filtered + 1] = m
                        end
                    end
                    return filtered
                end
            end)
            hookMethod(MarkMgr, "GetMarksByGroup", function(orig)
                return function(self, groupId)
                    if isBypassActive() and ourMarkGroups[groupId] then return {} end
                    return orig(self, groupId)
                end
            end)
        end
    end)

    pcall(function()
        if type(_G.Replay_IsEnemyFrameUIExisted) == "function" then
            local orig = _G.Replay_IsEnemyFrameUIExisted
            _G.Replay_IsEnemyFrameUIExisted = function(...)
                if isBypassActive() then return false end
                return orig(...)
            end
        end
        if type(_G.Replay_CreateEnemyFrameUI) == "function" then
            local orig = _G.Replay_CreateEnemyFrameUI
            _G.Replay_CreateEnemyFrameUI = function(...)
                if isBypassActive() then
                    local backup = _G.ReportEnemyFrameUI or nop
                    _G.ReportEnemyFrameUI = nop
                    local res = orig(...)
                    _G.ReportEnemyFrameUI = backup
                    return res
                end
                return orig(...)
            end
        end
    end)

    pcall(function()
        local UUserWidget = tryImport("UserWidget")
        if UUserWidget then
            hookMethod(UUserWidget, "AddToViewport", function(orig)
                return function(self, ...)
                    if isBypassActive() and self and self.ESPWidget then return end
                    return orig(self, ...)
                end
            end)
        end
    end)

    _G._MATERIAL_GETTERS_HOOKED = true
    _G.__ULTIMATE_WH_BYPASS_LOADED = true
end

-- ========================================================================
-- ⚡ 2. AIMBOT / TOUCH-AIM & SHOOTVERIFY PROTECTION (GL + 64-BIT)
-- ========================================================================
local function InstallAimbotRecoilBypass()
    if _G.__AIMBOT_BYPASS_LOADED then return end

    pcall(function()
        local ShootVerify = safe_require("GameLua.Dev.Subsystem.ShootVerifySubSystemClient")
        if ShootVerify then
            hookMethod(ShootVerify, "VerifyShot", function(orig)
                return function(self, ...)
                    if not isBypassActive() then return orig(self, ...) end
                    local ok, res = pcall(orig, self, ...)
                    if ok and res ~= nil then return true end
                    return true
                end
            end)
            for _, m in ipairs({"VerifyBulletHit", "CheckBulletTrajectory", "VerifyAimPoint"}) do
                hookMethod(ShootVerify, m, function() return returnTrue end)
            end
            ShootVerify.OnShootVerifyFailed = nop
            ShootVerify.ReportShootVerifyFail = nop
        end
    end)

    _G.__AIMBOT_BYPASS_LOADED = true
end

-- ========================================================================
-- ⚡ 3. ORGANIC STATS NORMALIZER, PAK-SIZE & SCREENSHOT GUARD
-- ========================================================================
local function InstallAdvancedDetectionBypass()
    if _G.__ADVANCED_BYPASS_LOADED then return end

    local matchStats = { totalShots = 0, totalHits = 0, headshots = 0, kills = 0 }
    pcall(function()
        local Weapon = tryImport("ShootWeaponEntity") or tryImport("ShootWeaponEntityComp")
        if Weapon then
            hookMethod(Weapon, "Fire", function(orig)
                return function(self, ...)
                    if isBypassActive() then matchStats.totalShots = matchStats.totalShots + 1 end
                    return orig(self, ...)
                end
            end)
        end

        local Actor = tryImport("Actor")
        if Actor then
            hookMethod(Actor, "TakeDamage", function(orig)
                return function(self, DamageAmount, DamageEvent, EventInstigator, DamageCauser)
                    if isBypassActive() and slua_GameFrontendHUD and EventInstigator == slua_GameFrontendHUD:GetPlayerController() then
                        matchStats.totalHits = matchStats.totalHits + 1
                        if self and self.IsDead and self:IsDead() then
                            matchStats.kills = matchStats.kills + 1
                        end
                    end
                    return orig(self, DamageAmount, DamageEvent, EventInstigator, DamageCauser)
                end
            end)
        end

        local function patchGameReportUtils(GameReportUtils)
            if type(GameReportUtils) ~= "table" or _patchedTables[GameReportUtils] then return end
            _patchedTables[GameReportUtils] = true
            GameReportUtils.BugglyPostExceptionFull = returnFalse
            GameReportUtils.CheckCanBugglyPostException = returnFalse
            GameReportUtils.ReplayReportData = nop
            GameReportUtils.ReportGameException = nop
            GameReportUtils.PostException = nop
            hookMethod(GameReportUtils, "ReportGameResult", function(orig)
                return function(self, data)
                    if isBypassActive() and type(data) == "table" then
                        if type(data.headshotRate) == "number" and data.headshotRate > 0.28 then
                            data.headshotRate = 0.22 + math.random() * 0.05
                        end
                        if type(data.accuracy) == "number" and data.accuracy > 0.52 then
                            data.accuracy = 0.42 + math.random() * 0.08
                        end
                    end
                    return orig(self, data)
                end
            end)
        end
        _G.__Aye641PatchGameReportUtils = patchGameReportUtils
        patchGameReportUtils(package.loaded["GameLua.Mod.BaseMod.GamePlay.GameReport.GameReportUtils"])

        local function patchShowResult(ShowResult)
            if type(ShowResult) ~= "table" or _patchedTables[ShowResult] then return end
            _patchedTables[ShowResult] = true
            hookMethod(ShowResult, "ReceiveData", function(orig)
                return function(self, resultData)
                    if isBypassActive() and type(resultData) == "table" then
                        if type(resultData.Accuracy) == "number" and resultData.Accuracy > 0.52 then
                            resultData.Accuracy = (40 + math.random(0, 10)) / 100
                        end
                        if type(resultData.HeadShotRate) == "number" and resultData.HeadShotRate > 0.28 then
                            resultData.HeadShotRate = (18 + math.random(0, 8)) / 100
                        end
                    end
                    return orig(self, resultData)
                end
            end)
        end
        _G.__Aye641PatchShowResult = patchShowResult
        patchShowResult(package.loaded["GameLua.Mod.BaseMod.Client.BattleResult.ProcessBase.BattleResultShowResultLogic"])
    end)

    pcall(function()
        local FileHelper = tryImport("FFileHelper")
        if FileHelper then
            hookMethod(FileHelper, "GetFileSize", function(orig)
                return function(...)
                    local a1, a2 = select(1, ...), select(2, ...)
                    local path = (a1 == FileHelper) and a2 or a1
                    local size = orig(...)
                    if isBypassActive() and (not size or size <= 0) and path and tostring(path):lower():find(".pak", 1, true) then
                        return 2000000000
                    end
                    return size
                end
            end)
        end
        local SSMgr = tryImport("ScreenshotManager")
        if SSMgr then
            SSMgr.RequestScreenshot = returnFalse
            SSMgr.HasPendingScreenshot = returnFalse
        end
        local Screenshot = tryImport("ScreenshotMTDer") or tryImport("ScreenshotMaker")
        if Screenshot then
            Screenshot.MTDePicture = returnEmptyString
            Screenshot.ReMTDePicture = returnEmptyString
            Screenshot.HasCaptured = returnTrue
            Screenshot.TakeScreenshot = nop
            Screenshot.MakePicture = returnEmptyString
            Screenshot.ReMakePicture = returnEmptyString
        end
    end)

    _G.__ADVANCED_BYPASS_LOADED = true
end

-- ========================================================================
-- ⚡ 4. CONSISTENT HARDWARE / DEVICE SPOOF (PERSISTED, ZERO MISMATCH)
-- ========================================================================
local function InstallDeviceBanBypass()
    if _G.__DEVICE_BAN_BYPASS_LOADED then return end

    local function generateFakeId(length)
        local chars = "0123456789ABCDEF"
        local t = {}
        for i = 1, length do
            local idx = math.random(1, 16)
            t[i] = chars:sub(idx, idx)
        end
        return table.concat(t)
    end

    local hwCachePath = "ShadowTrackerExtra/Saved/SaveGames/.sys_hw_cache"
    local fakeDeviceID, fakeAndroidID, fakeMac, fakeIMEI

    pcall(function()
        local f = io and io.open and io.open(hwCachePath, "r")
        if f then
            local content = f:read("*a")
            f:close()
            local d, a, m, im = content:match("([^\n]+)\n([^\n]+)\n([^\n]+)\n([^\n]+)")
            if d and a and m and im then
                fakeDeviceID, fakeAndroidID, fakeMac, fakeIMEI = d, a, m, im
            end
        end
    end)

    if not fakeDeviceID then
        fakeDeviceID = generateFakeId(32)
        fakeAndroidID = generateFakeId(16)
        fakeMac = string.format("%02X:%02X:%02X:%02X:%02X:%02X",
            0x02, math.random(0, 255), math.random(0, 255),
            math.random(0, 255), math.random(0, 255), math.random(0, 255))
        fakeIMEI = "35" .. tostring(math.random(100000, 999999)) .. tostring(math.random(100000, 999999))
        pcall(function()
            local f = io and io.open and io.open(hwCachePath, "w")
            if f then
                f:write(table.concat({ fakeDeviceID, fakeAndroidID, fakeMac, fakeIMEI }, "\n"))
                f:close()
            end
        end)
    end

    pcall(function()
        local SystemInfo = tryImport("SystemInfo")
        if SystemInfo then
            hookMethod(SystemInfo, "GetDeviceID", function(orig) return function() if isBypassActive() then return fakeDeviceID end return orig() end end)
            hookMethod(SystemInfo, "GetUniqueDeviceId", function(orig) return function() if isBypassActive() then return fakeDeviceID end return orig() end end)
            hookMethod(SystemInfo, "GetMacAddress", function(orig) return function() if isBypassActive() then return fakeMac end return orig() end end)
            hookMethod(SystemInfo, "GetAndroidId", function(orig) return function() if isBypassActive() then return fakeAndroidID end return orig() end end)
            hookMethod(SystemInfo, "GetIMEI", function(orig) return function() if isBypassActive() then return fakeIMEI end return orig() end end)
            hookMethod(SystemInfo, "GetDeviceName", function(orig) return function() if isBypassActive() then return "Pixel 6" end return orig() end end)
        end
    end)

    pcall(function()
        local Build = tryImport("Build")
        if Build then
            local propDefaults = {
                Fingerprint = "google/oriole/oriole:13/TQ1A.221205.011/2022120500:user/release-keys",
                Serial = "R5CT" .. fakeAndroidID:sub(1, 7),
                Hardware = "oriole",
                Brand = "google",
                Model = "Pixel 6",
                Manufacturer = "Google",
                Product = "oriole",
                Device = "oriole",
                Board = "gs101",
            }
            for prop, val in pairs(propDefaults) do
                hookMethod(Build, prop, function(orig)
                    return function() if isBypassActive() then return val end return orig() end
                end)
            end
            if Build.VERSION then
                hookMethod(Build.VERSION, "SDK_INT", function(orig)
                    return function() if isBypassActive() then return 33 end return orig() end
                end)
            end
        end
    end)

    pcall(function()
        local TssSdk = _G.TssSdk
        if type(TssSdk) == "table" then
            TssSdk.VerifyModule = returnTrue
            TssSdk.VerifyFileSignature = returnTrue
            TssSdk.CheckIntegrity = returnTrue
            TssSdk.ScanProcess = returnEmptyTable
            TssSdk.ScanMemory = function() return true, {} end
            TssSdk.IsEmulator = returnFalse
            TssSdk.CheckKernel = function() return true, { status = "verified", tampered = false } end
            TssSdk.VerifyBoot = function() return true, { locked = true, verified = true } end
            hookMethod(TssSdk, "GetDeviceInfo", function(orig)
                return function()
                    if not isBypassActive() then return orig() end
                    return {
                        deviceId = fakeDeviceID, androidId = fakeAndroidID, mac = fakeMac, imei = fakeIMEI,
                        model = "Pixel 6", brand = "google", sdkInt = 33,
                        fingerprint = "google/oriole/oriole:13/TQ1A.221205.011/2022120500:user/release-keys"
                    }
                end
            end)
            hookMethod(TssSdk, "GetFingerprint", function(orig)
                return function()
                    if isBypassActive() then return "google/oriole/oriole:13/TQ1A.221205.011/2022120500:user/release-keys" end
                    return orig()
                end
            end)
            hookMethod(TssSdk, "GetClientID", function(orig)
                return function() if isBypassActive() then return fakeDeviceID end return orig() end
            end)
            -- Pass TssSdk.OnRecvData through so server heartbeats never time out on GL
        end
    end)

    _G.__AYE641_FAKE_HWID = fakeDeviceID
    pcall(function()
        if _G.DeviceID then _G.DeviceID = fakeDeviceID end
        if _G.AndroidID then _G.AndroidID = fakeAndroidID end
        if _G.MacAddress then _G.MacAddress = fakeMac end
        if _G.IMEI then _G.IMEI = fakeIMEI end
    end)

    _G.__DEVICE_BAN_BYPASS_LOADED = true
end

-- ========================================================================
-- ⚡ 5. SECURITY SUBSYSTEM, REQUIRE, CALLBACKS, RPC & IO SANITIZER (GL 64-BIT)
-- ========================================================================
local function InstallUnifiedSecurityBypass()
    if _G.__UNIFIED_SEC_BYPASS_LOADED then return end

    -- Block only genuine violation/cheat/crash/telemetry reports; NEVER hard-drop heartbeats
    local blockedFuncSet = {}
    do
        local names = {
            "reportsecattackflow", "reportverifyinfoflow", "reportplayerbehavior", "reportteammathurt",
            "reportmiskillbyteammate", "reportforbitpick", "sendtsssdkantidatatolobby",
            "senddserrorlogtolobby", "senddshawkeyepatrollogtolobby", "sendsectlog",
            "senddataminingtlog", "onclientcrashreport", "onplayerrpcvalidatefailed",
            "reportaimbot", "reportspeedhack", "reportmagicbullet", "reportwallhack",
            "reportwallhackesp", "sendespdata", "uploadespinfo", "reportespbox",
            "reportesphealth", "reportminimapesp", "reportenemyframeui", "marksuspiciousesp",
            "reportabnormalmaterial", "reportdepthtestchange", "reportmemoryexception",
            "reportmaterialscan", "reportshaderoverride", "onaimassistdetected",
            "onrecoilanomaly", "onfirerateanomaly", "reportshootverifyfail",
            "reporthitintegrity", "clientsecplayerkillflow", "anticheatreport",
            "cheatdetection", "violationreport", "securityviolation",
            "filemismatchreport", "onfilecorrupted", "reportphysicsasset",
            "reportbodysetup", "onphysicsassetmodified", "onbodysetupmodified",
            "reportabnormalhit", "paksizeupload", "clienttoolsreport",
            "checkweaponmodify", "reportweaponmodify", "reportfilemodify", "reportpakmodify",
            "reportdatachanged", "sendanticheatdata", "reportabnormalshoot",
            "onweaponattrchanged", "reportphysicsassetchanged",
            "reportbullettrace", "send_godzilla_ban_req", "send_access_restriction_req",
            "send_access_restriction_notify", "on_player_cheat_state_notify"
        }
        for i = 1, #names do
            blockedFuncSet[names[i]] = true
        end
    end

    local function silenceTable(tbl)
        if type(tbl) ~= "table" or _patchedTables[tbl] then return end
        _patchedTables[tbl] = true
        pcall(function()
            for k, v in pairs(tbl) do
                if type(v) == "function" then
                    local lk = tostring(k):lower():gsub("[^%w]", "")
                    if blockedFuncSet[lk] then
                        tbl[k] = nop
                    end
                end
            end
        end)
    end

    local function sanitizeBanPayload(tbl)
        if type(tbl) ~= "table" then return end
        for _, k in ipairs({"ban_time", "BanTime", "banTime", "duration", "Duration", "left_time", "leftTime", "LeftBanTime", "end_time", "endTime", "EndTime", "ban_type", "BanType", "reason_code", "ReasonCode"}) do
            if type(tbl[k]) == "number" then tbl[k] = 0 end
        end
        for _, k in ipairs({"is_ban", "IsBan", "isBan", "is_banned", "IsBanned", "is_forever", "IsForever", "IsBanForever"}) do
            if tbl[k] ~= nil then tbl[k] = false end
        end
    end

    local function patchBanAndShootModule(mod, ln)
        if type(mod) ~= "table" then return end
        if ln:find("ban", 1, true) or ln:find("accessrestriction", 1, true) then
            for _, fn in ipairs({"GetBanTime", "GetBanDuration", "GetBanEndTime", "GetLeftBanTime", "GetBanLeftTime"}) do
                if mod[fn] ~= nil then mod[fn] = returnZero end
            end
            for _, fn in ipairs({"CheckBanStatus", "IsBanForever", "IsBanned", "CheckIsBanned"}) do
                if mod[fn] ~= nil then mod[fn] = returnFalse end
            end
            for _, fn in ipairs({"OnSyncBanInfo", "OnNotifyWarningTips", "ShowBanTips", "ShowBanMsg", "on_player_cheat_state_notify"}) do
                if type(mod[fn]) == "function" then
                    local origFn = mod[fn]
                    mod[fn] = function(a1, a2, ...)
                        if isBypassActive() then
                            sanitizeBanPayload(a1)
                            sanitizeBanPayload(a2)
                            return
                        end
                        return origFn(a1, a2, ...)
                    end
                end
            end
            for _, fn in ipairs({"ReqBanInfo", "send_godzilla_ban_req", "send_access_restriction_req", "send_access_restriction_notify"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if _G.Aye641EnableAggressiveBypasses == true and ln:find("shootverify", 1, true) then
            for _, fn in ipairs({"VerifyShot", "VerifyBulletHit", "CheckBulletTrajectory", "VerifyAimPoint"}) do
                if mod[fn] ~= nil then mod[fn] = returnTrue end
            end
            for _, fn in ipairs({"OnShootVerifyFailed", "ReportShootVerifyFail"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("gamereportutils", 1, true) and type(_G.__Aye641PatchGameReportUtils) == "function" then
            pcall(_G.__Aye641PatchGameReportUtils, mod)
        end
        if ln:find("battleresultshowresultlogic", 1, true) and type(_G.__Aye641PatchShowResult) == "function" then
            pcall(_G.__Aye641PatchShowResult, mod)
        end
        if ln:find("report_replay", 1, true) then
            for _, fn in ipairs({"ReportReplay", "SendReportReq", "UploadReplay"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("chat_voice_report", 1, true) then
            for _, fn in ipairs({"ReportVoiceData", "ReportVoiceText"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("chat_voice_doctor", 1, true) then
            for _, fn in ipairs({"UploadVoiceLog", "UploadVoiceException"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("battlereporthandler", 1, true) then
            for _, fn in ipairs({"send_battle_report", "send_battle_result", "send_vod_game_report_req", "send_get_game_report_req", "send_batch_get_game_report_req"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("clienterrorreporthandler", 1, true) then
            for _, fn in ipairs({"send_client_error_report", "send_client_crash_report", "send_client_tools_batch_report_req"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("clienttloghandler", 1, true) then
            for k, v in pairs(mod) do
                if type(v) == "function" and (k:find("send") or k:find("report") or k:find("log")) then
                    mod[k] = nop
                end
            end
        end
        if ln:find("lobbypingreporthandler", 1, true) then
            for _, fn in ipairs({"send_lobby_ping_report", "send_ingame_ping_report"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("bughandler", 1, true) then
            for _, fn in ipairs({"send_report_bug_info", "send_report_bug_feedback"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("inspectionsystemreport", 1, true) then
            for _, fn in ipairs({
                "AskForInspector", "ReportEnemy", "KickOutOneTeam", "OnReceiveInspectCmd",
                "ClientReportData", "SendReportToInspector", "SendKickOutOneTeam",
                "ClientNotifyInspectorImplementation", "RecvNotifyInspector",
                "ServerKickOutOneTeamByPlayerImplementation", "AddReportedCount",
                "AddInspectionRecord", "BanPlayerByInspection", "BroadCastToAllInspector",
                "ServerReportToInspectorImplementation", "InitPlayerInspectionInfo"
            }) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("pak_util", 1, true) or ln:find("odpak", 1, true) or ln:find("puffer", 1, true) then
            for _, fn in ipairs({"IsFileExistsWithOutPakCheck", "IsFileExist", "CheckPakFileSize", "CheckPakCrc", "VerifyPak", "VerifyFileMD5"}) do
                if mod[fn] ~= nil then mod[fn] = returnTrue end
            end
            for _, fn in ipairs({"DoubleCheckDownloadState", "UpdatePkgCheckInfo", "UpdateLocalPkgIntoCSC", "ReportDownloadError", "ReportEvent", "ReportDownloadResult", "ReportODPTDError", "ReportSkinError"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
    end

    -- Case-insensitive require hook
    local origRequire = require
    local securityPathPatterns = {
        "security", "anticheat", "integrity", "reportplayer", "hawkeye",
        "swifthawk", "tsssdk", "shootverify", "coronalab", "higgsboson",
        "ban_util", "clientbanlogic", "logic_tt_ban", "godzillaban",
        "accessrestriction", "puffer_tlog", "odpak", "pak_util",
        "crashkit", "clienttoolsreport", "gamereport", "battleresultshowresultlogic",
        "report_replay", "chat_voice_report", "chat_voice_doctor",
        "battlereporthandler", "clienterrorreporthandler", "clienttloghandler",
        "lobbypingreporthandler", "bughandler", "inspectionsystemreport"
    }
    local function isSecurityModule(name)
        local ln = tostring(name):lower()
        for i = 1, #securityPathPatterns do
            if ln:find(securityPathPatterns[i], 1, true) then return true end
        end
        return false
    end
    local dummyModules = {
        ["GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent"] = true,
        ["GameLua.Mod.BaseMod.Common.Security.AvatarCheckCallback"] = true,
        ["GameLua.Mod.BaseMod.Common.Security.GameSafeCallbacks"] = true,
    }
    local reqChecked = {}
    _G.require = function(name)
        if dummyModules[name] then
            return { bMHActive = false, bCallPreReplication = false, BlackList = {} }
        end
        local mod = origRequire(name)
        if not reqChecked[name] then
            reqChecked[name] = true
            if type(mod) == "table" and isSecurityModule(name) then
                silenceTable(mod)
                patchBanAndShootModule(mod, tostring(name):lower())
            end
        end
        return mod
    end

    local secSubs = {
        FileCheckSubsystem = true, AssetCheckSubsystem = true, IntegrityCheckSubsystem = true, PakCheckSubsystem = true,
        ClientWallhackDetectionSubsystem = true, ClientESPDetectionSubsystem = true,
        ClientAimTrackingSubsystem = true, ClientAntiCheatSubsystem = true,
        ClientHawkEyePatrolSubsystem = true, DSHawkEyePatrolSubsystem = true,
        CoronaLabSubsystem = true, PlayerSecurityInfoSubsystem = true,
        ClientSecMrpcsFlowSubsystem = true, MrpcsFlowSubsystem = true,
        ShootVerifySubSystemClient = true, PhysicsCheckSubsystem = true, HitCheckSubsystem = true, MemoryCheckSubsystem = true,
        AvatarExceptionSubsystem = true, GameReportSubsystem = true,
        SwiftHawkSubsystem = true, ClientReportPlayerSubsystem = true, DSReportPlayerSubsystem = true,
        ModifierExceptionSubsystem = true, ClientRenderCheckSubsystem = true,
        ClientMemoryGuardSubsystem = true, ClientKernelCheckSubsystem = true,
        RescueBtnReplayTraceSubsystem = true, ReplaySubsystem = true
    }

    local _patchedSubsystems = setmetatable({}, { __mode = "k" })
    local function patchSubsystem(name, sub)
        local st = type(sub)
        if (st ~= "table" and st ~= "userdata") or _patchedSubsystems[sub] then return end
        _patchedSubsystems[sub] = true
        if name == "ShootVerifySubSystemClient" and _G.Aye641EnableAggressiveBypasses ~= true then return end
        silenceTable(sub)
        pcall(function()
            for k, v in pairs(sub) do
                if type(v) == "function" then
                    local sk = tostring(k)
                    if sk:find("Report", 1, true) or sk:find("Detect", 1, true) or sk:find("Scan", 1, true) then
                        sub[k] = nop
                    end
                end
            end
        end)
        if name == "ClientKernelCheckSubsystem" then
            sub.IsKernelClean = function() return true, { code = 0, message = "clean" } end
            sub.IsBootloaderLocked = returnTrue
        elseif name == "ClientMemoryGuardSubsystem" then
            sub.IsMemoryClean = function() return true, { code = 0 } end
            sub.ScanResult = function() return "clean" end
        elseif name == "ClientWallhackDetectionSubsystem" then
            sub.IsVisionNormal = returnTrue
        elseif name == "ClientESPDetectionSubsystem" then
            sub.HasESP = returnFalse
            sub.CheckOverlay = function() return "clean" end
        elseif name == "ClientAimTrackingSubsystem" then
            sub.GetAimData = function()
                return { accuracy = math.random(34, 48), headshotRate = math.random(14, 24), trackingTime = math.random(140, 260), aimLockCount = 0 }
            end
            sub.IsAimNormal = returnTrue
            sub.GetAimBotScore = returnZero
            sub.CheckAimLock = returnFalse
            sub.IsAutoAimActive = returnFalse
            sub.GetAimAssistData = function() return { active = false, lockCount = 0 } end
        elseif name == "ClientHawkEyePatrolSubsystem" then
            sub.GetPatrolData = returnEmptyTable
            sub.IsBeingWatched = returnFalse
            sub.GetSpectatorCount = returnZero
        elseif name == "ClientRenderCheckSubsystem" then
            sub.IsRenderClean = returnTrue
            sub.GetRenderState = function() return "normal" end
        elseif name == "ShootVerifySubSystemClient" or name == "PhysicsCheckSubsystem" or name == "HitCheckSubsystem" then
            sub.OnShootVerifyFailed = nop
            sub.VerifyShot = returnTrue
            sub.VerifyBulletHit = returnTrue
            sub.CheckHitBox = returnTrue
            sub.CheckPhysicsAsset = returnTrue
            sub.CheckBodySetup = returnTrue
            sub.CheckAggGeom = returnTrue
            sub.VerifyPhysicsState = returnTrue
            sub.IsAssetModified = returnFalse
            sub.IsPhysicsModified = returnFalse
            sub.ReportPhysicsError = nop
            sub.UploadPhysicsData = nop
            sub.ReportAbnormalHit = nop
            sub.ReportHitCheckFail = nop
        elseif name == "FileCheckSubsystem" or name == "IntegrityCheckSubsystem" or name == "PakCheckSubsystem" or name == "AssetCheckSubsystem" then
            sub.VerifyAsset = returnTrue
            sub.CheckAssetIntegrity = returnTrue
            sub.IsAssetModified = returnFalse
            sub.StartCheck = nop
            sub.StopCheck = nop
            sub.ReportAbnormalFile = nop
        elseif name == "GameReportSubsystem" or name == "ReplaySubsystem" or name == "RescueBtnReplayTraceSubsystem" then
            sub.ReplayReportData = returnFalse
            sub.CheckCanBugglyPostException = returnFalse
            sub.BugglyPostExceptionFull = returnFalse
            sub.GetClientReplayDataReporter = function() return nil end
            if sub.timer then pcall(sub.RemoveGameTimer, sub, sub.timer) end
        end
    end

    pcall(function()
        local sm = safe_require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if not sm then return end
        for sn in pairs(secSubs) do
            local ok, s = pcall(sm.Get, sm, sn)
            if ok and s then patchSubsystem(sn, s) end
        end
        if not _patchedTables[sm] and type(sm.Get) == "function" then
            _patchedTables[sm] = true
            local realGet = sm.Get
            sm.Get = function(self, name)
                local reqName = (self == sm) and name or self
                local sub = realGet(self, name)
                if secSubs[reqName] and sub then
                    patchSubsystem(reqName, sub)
                end
                return sub
            end
        end
    end)

    -- In-place GameplayCallbacks patching (preserves existing cached references)
    do
        local realGC = _G.GameplayCallbacks
        if type(realGC) == "table" and not _patchedTables[realGC] then
            _patchedTables[realGC] = true
            silenceTable(realGC)
            local blockedStates = {
                cheatdetected = true, banned = true, kicked = true,
                suspended = true, violationdetected = true, integrityfailure = true, securityviolation = true
            }
            if type(realGC.OnDSPlayerStateChanged) == "function" then
                local oldStateChanged = realGC.OnDSPlayerStateChanged
                realGC.OnDSPlayerStateChanged = function(UID, state, ...)
                    if isBypassActive() and state then
                        local s = tostring(state):lower()
                        if blockedStates[s] or s:find("cheat", 1, true) or s:find("ban", 1, true) or s:find("integrity", 1, true) then
                            return
                        end
                    end
                    return oldStateChanged(UID, state, ...)
                end
            end
            local mt = getmetatable(realGC) or {}
            local oldNewIndex = mt.__newindex
            mt.__newindex = function(t, k, v)
                if type(v) == "function" then
                    local lk = tostring(k):lower():gsub("[^%w]", "")
                    if blockedFuncSet[lk] then v = nop end
                end
                if oldNewIndex then return oldNewIndex(t, k, v) end
                rawset(t, k, v)
            end
            setmetatable(realGC, mt)
        end
    end

    -- EventSystem security filter
    pcall(function()
        local ES = safe_require("GameLua.Mod.BaseMod.Common.EventSystem") or _G.EventSystem
        if type(ES) == "table" and not _patchedTables[ES] and type(ES.postEvent) == "function" then
            _patchedTables[ES] = true
            local origPost = ES.postEvent
            ES.postEvent = function(...)
                if isBypassActive() then
                    local a1 = select(1, ...)
                    local shift = (a1 == ES) and 1 or 0
                    local eventType = select(1 + shift, ...)
                    local eventID = select(2 + shift, ...)
                    local sType = tostring(eventType or ""):lower()
                    local sID = tostring(eventID or ""):lower()
                    if sID:find("security", 1, true) or sID:find("cheat", 1, true) or sType:find("security", 1, true) then
                        return
                    end
                end
                return origPost(...)
            end
        end
    end)

    -- Higgs Boson / Avatar check
    pcall(function()
        local Higgs = safe_require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
        if type(Higgs) == "table" then
            Higgs.bMHActive = false
            Higgs.bCallPreReplication = false
            if Higgs.ControlMHActive then Higgs.ControlMHActive = nop end
            if Higgs.StartAvatarCheck then Higgs.StartAvatarCheck = nop end
            if type(Higgs.BlackList) == "table" then
                for k in pairs(Higgs.BlackList) do Higgs.BlackList[k] = nil end
            end
        end
        if type(_G.AvatarCheckCallback) == "table" then
            _G.AvatarCheckCallback.StartAvatarCheck = nop
            _G.AvatarCheckCallback.OnReportItemID = nop
            _G.AvatarCheckCallback.BlackList = {}
        end
        if type(_G.GameSafeCallbacks) == "table" then
            _G.GameSafeCallbacks.bMHActive = false
        end
        _G.BlackList = {}
    end)

    -- Pak/Console CVars & CrashKit/TLog blockers (leave legitimate game SDKs untouched)
    pcall(function()
        if rawget(_G, "slua_loader") then
            rawget(_G, "slua_loader").verifyBytecode = returnTrue
            rawget(_G, "slua_loader").checkIntegrity = returnTrue
        end
        if package.loaded["slua.serialize"] then
            package.loaded["slua.serialize"].check = returnTrue
            package.loaded["slua.serialize"].verify = returnTrue
        end

        local KSL = tryImport("KismetSystemLibrary")
        if KSL and KSL.ExecuteConsoleCommand then
            local worldCtx = (slua and slua.getWorld and slua.getWorld()) or nil
            for _, cvarCmd in ipairs({
                "pak.DisablePakSignatureCheck 1",
                "pakchunk.EnableSignatureCheck 0",
                "s.VerifyPak 0",
                "pak.FileCRCGuard.EnableObbFiles 0",
                "pak.FileCRCGuard.EnableDownloadedPaks 0",
                "pak.FileCRCGuard.EnableMountedPaks 0",
                "r.CheckLocalPakContentHashTrue 0",
                "r.OpenLocalHashPakCheck 0"
            }) do
                pcall(KSL.ExecuteConsoleCommand, worldCtx, cvarCmd)
            end
        end

        local AvatarUtils = package.loaded["AvatarUtils"] or _G.AvatarUtils
        if AvatarUtils then
            AvatarUtils.CheckIsWeaponInBlackList = returnFalse
            AvatarUtils.IsValidAvatar = returnTrue
            AvatarUtils.CheckAvatarIntegrity = returnTrue
            AvatarUtils.ReportInvalidAvatar = nop
        end
        if _G.CrashSight then
            _G.CrashSight.ReportException = nop; _G.CrashSight.SetCustomData = nop
            _G.CrashSight.SendCrash = nop; _G.CrashSight.ReportUserException = nop
        end
        for _, nm in ipairs({"Bugly", "Bugly2", "CrashReport", "TSSException"}) do
            local lib = package.loaded[nm] or _G[nm]
            if lib then
                if lib.ReportException then lib.ReportException = nop end
                if lib.ReportError then lib.ReportError = nop end
                if lib.SendReport then lib.SendReport = nop end
            end
        end
    end)

    -- Selective Packet / RPC blocker (NEVER block heartbeat, tss, anogs, or mrpcs ping)
    local blockedPacketKeywords = {
        "esp", "aimbot", "wallhack", "magicbullet", "speedhack", "shootverify",
        "cheat", "violation", "abnormalhit", "paksizeupload", "clienttoolsreport",
        "crashkit", "onphysicsassetmodified", "onbodysetupmodified", "secattack"
    }
    local pktCache, pktCacheCount = {}, 0
    local function isPacketBlocked(name)
        if not isBypassActive() or not name then return false end
        local cached = pktCache[name]
        if cached ~= nil then return cached end
        local n = tostring(name):lower()
        local blocked = false
        for i = 1, #blockedPacketKeywords do
            if n:find(blockedPacketKeywords[i], 1, true) then
                blocked = true
                break
            end
        end
        if pktCacheCount < 512 then
            pktCache[name] = blocked
            pktCacheCount = pktCacheCount + 1
        end
        return blocked
    end

    pcall(function()
        if NetUtil and not _patchedTables[NetUtil] and type(NetUtil.SendPacket) == "function" then
            _patchedTables[NetUtil] = true
            local origSend = NetUtil.SendPacket
            NetUtil.SendPacket = function(...)
                local a1 = select(1, ...)
                local pname = (a1 == NetUtil) and select(2, ...) or a1
                if isPacketBlocked(pname) then return nil end
                return origSend(...)
            end
        end
        if type(_G.SendRPC) == "function" and not _G.__aye_rpc_blocked then
            local origRPC = _G.SendRPC
            _G.SendRPC = function(rpcName, ...)
                if isPacketBlocked(rpcName) then return end
                return origRPC(rpcName, ...)
            end
            _G.__aye_rpc_blocked = true
        end
    end)

    -- Surgical HTTP blocker (keeps CDN, login, gvoice, and game services intact)
    local BLACKLIST_HOSTS = {
        "crashsight", "bugly", "wetest", "reportlog", "logupload", "tdos",
        "down.anticheatexpert.com", "asia.csoversea.mbgame.anticheatexpert.com",
        "feedback.wh", "beacon", "log.tav.qq"
    }
    local httpCache, httpCacheCount = {}, 0
    local function isBlacklisted(str)
        if type(str) ~= "string" then return false end
        local cached = httpCache[str]
        if cached ~= nil then return cached end
        local low = str:lower()
        local blocked = false
        for i = 1, #BLACKLIST_HOSTS do
            if low:find(BLACKLIST_HOSTS[i], 1, true) then
                blocked = true
                break
            end
        end
        if httpCacheCount < 256 then
            httpCache[str] = blocked
            httpCacheCount = httpCacheCount + 1
        end
        return blocked
    end

    pcall(function()
        if type(_G.HttpRequest) == "function" and not _G.__aye_http_blocked then
            local origHttp = _G.HttpRequest
            _G.HttpRequest = function(url, ...)
                if isBypassActive() and isBlacklisted(url) then return nil end
                return origHttp(url, ...)
            end
            _G.__aye_http_blocked = true
        end
        if _G.FHttpModule and _G.FHttpModule.CreateRequest and not _patchedTables[_G.FHttpModule] then
            _patchedTables[_G.FHttpModule] = true
            local origFH = _G.FHttpModule.CreateRequest
            local function makeDummyReq()
                return { SetURL = nop, SetVerb = nop, SetHeader = nop, SetContentAsString = nop, ProcessRequest = returnFalse, CancelRequest = nop, OnProcessRequestComplete = {} }
            end
            _G.FHttpModule.CreateRequest = function(...)
                local a1, a2 = select(1, ...), select(2, ...)
                local url = type(a1) == "string" and a1 or (type(a2) == "string" and a2 or nil)
                if isBypassActive() and url and isBlacklisted(url) then return makeDummyReq() end
                local req = origFH(...)
                if isBypassActive() and req and (type(req) == "userdata" or type(req) == "table") and not _patchedTables[req] then
                    _patchedTables[req] = true
                    pcall(function()
                        if type(req.SetURL) == "function" then
                            local origSetURL = req.SetURL
                            req.SetURL = function(r, u, ...)
                                if isBypassActive() and isBlacklisted(u) then r.__aye_blocked_req = true; return end
                                return origSetURL(r, u, ...)
                            end
                            if type(req.ProcessRequest) == "function" then
                                local origProc = req.ProcessRequest
                                req.ProcessRequest = function(r, ...)
                                    if isBypassActive() and r.__aye_blocked_req then return false end
                                    return origProc(r, ...)
                                end
                            end
                        end
                    end)
                end
                return req
            end
        end
    end)

    -- Surgical io.open write blocker (avoids breaking legitimate config/cache writes)
    pcall(function()
        if io and type(io.open) == "function" and not _G.__aye_io_blocked then
            local FILE_KEYWORDS = {
                "bugly", "crashsight", "aps_log", "mtp_detect", "ue4crash",
                "client_error", "anogs_log", "hawkeye", "swifthawk", "tlog"
            }
            local orig_io_open = io.open
            io.open = function(path, mode)
                if isBypassActive() and type(mode) == "string" then
                    local m1 = mode:sub(1, 1)
                    if m1 == "w" or m1 == "a" or mode:find("+", 1, true) then
                        if type(path) == "string" then
                            local lp = path:lower()
                            for i = 1, #FILE_KEYWORDS do
                                if lp:find(FILE_KEYWORDS[i], 1, true) then
                                    return nil, "Blocked"
                                end
                            end
                        end
                    end
                end
                return orig_io_open(path, mode)
            end
            _G.__aye_io_blocked = true
        end
    end)

    -- Pak / Puffer / CrashKit / TLog blockers
    pcall(function()
        -- Never force pak_util.IsFileExist / IsFileExistsWithOutPakCheck to return true:
        -- lying about missing map/sublevel paks stalls Lobby and leaves Match 2 terrain unloaded (floating pawn).
        for _, repMod in ipairs({
            "client.slua.logic.report.ReportPlatformCrashKit",
            "client.slua.logic.report.ClientToolsReport",
            "client.slua.logic.download.report.puffer_tlog"
        }) do
            local m = safe_require(repMod)
            if type(m) == "table" then
                silenceTable(m)
                if m.ForceSend then m.ForceSend = nop end
                if m.SendTLog then m.SendTLog = nop end
                if m.ShowNotice then m.ShowNotice = nop end
                if m.Report then m.Report = nop end
            end
        end
        local odpak = safe_require("client.slua.logic.download.puffer.odpak.puffer_odpak_manager")
        if type(odpak) == "table" then
            if odpak.DoubleCheckDownloadState then odpak.DoubleCheckDownloadState = nop end
            if odpak.UpdatePkgCheckInfo then odpak.UpdatePkgCheckInfo = nop end
            if odpak.UpdateLocalPkgIntoCSC then odpak.UpdateLocalPkgIntoCSC = nop end
            if odpak.CheckPakFileSize then odpak.CheckPakFileSize = returnTrue end
            if odpak.CheckPakCrc then odpak.CheckPakCrc = returnTrue end
            if odpak.VerifyPak then odpak.VerifyPak = returnTrue end
        end
        local pufferDl = safe_require("client.slua.logic.download.puffer.logic_puffer_downloader")
        if type(pufferDl) == "table" then
            silenceTable(pufferDl)
            if pufferDl.ReportDownloadError then pufferDl.ReportDownloadError = nop end
            if pufferDl.VerifyFileMD5 then pufferDl.VerifyFileMD5 = returnTrue end
        end
        pcall(function()
            if io and type(io.open) == "function" then
                local f = io.open("/proc/self/maps", "r")
                if f then
                    local maps = f:read("*a")
                    f:close()
                    if type(maps) == "string" and (maps:find("libaye641_bp.so", 1, true) or maps:find("libGPU_PSO.so", 1, true)) then
                        _G.__AYE641_NATIVE_BP = true
                    end
                end
            end
        end)
    end)

    _G.__UNIFIED_SEC_BYPASS_LOADED = true
end

-- ========================================================================
-- ⚡ 6. ZALETIK / MAGIC BULLET PHYSICS & HITBOX BYPASS
-- ========================================================================
local function InstallZaletikMagicBypass()
    if _G.__ZALETIK_BYPASS_LOADED then return end

    pcall(function()
        for _, wName in ipairs({"ShootWeaponEntity", "ShootWeaponEntityComp"}) do
            local Weapon = tryImport(wName)
            if Weapon then
                for _, m in ipairs({
                    "VerifyBulletHit", "CheckHitBox", "CheckBulletTrace",
                    "ServerVerifyHit", "ClientVerifyHit", "CheckHitPart",
                    "VerifyHitPart", "ValidateBulletHit", "CheckBulletHitValid",
                    "CheckBulletTrajectory", "VerifyAimPoint"
                }) do
                    hookMethod(Weapon, m, function(orig)
                        return function(self, ...)
                            if isBypassActive() then return true end
                            return orig(self, ...)
                        end
                    end)
                end
                for _, m in ipairs({
                    "ReportAbnormalHit", "ReportBulletTrace", "OnShootVerifyFailed",
                    "ReportHitCheckFail", "ReportAbnormalBullet"
                }) do
                    hookMethod(Weapon, m, function(orig)
                        return function(self, ...)
                            if isBypassActive() then return end
                            return orig(self, ...)
                        end
                    end)
                end
            end
        end

        local SkelMesh = tryImport("SkeletalMeshComponent")
        if SkelMesh then
            for _, m in ipairs({
                "CheckPhysicsAsset", "VerifyPhysicsAsset", "VerifySkeletalBodySetup",
                "CheckBoneHitbox", "CheckBodySetupExtent", "CheckAggGeomModified",
                "ValidatePhysicsState"
            }) do
                hookMethod(SkelMesh, m, function(orig)
                    return function(self, ...)
                        if isBypassActive() then return true end
                        return orig(self, ...)
                    end
                end)
            end
            for _, m in ipairs({
                "ReportPhysicsAssetChanged", "ReportPhysicsModified",
                "ReportHitboxTamper", "ReportBodySetupChanged"
            }) do
                hookMethod(SkelMesh, m, function(orig)
                    return function(self, ...)
                        if isBypassActive() then return end
                        return orig(self, ...)
                    end
                end)
            end
        end

        for _, pName in ipairs({"PhysicsAsset", "BodySetup", "SkeletalBodySetup"}) do
            local PhysAsset = tryImport(pName)
            if PhysAsset then
                for _, m in ipairs({
                    "VerifyBodySetup", "CheckAggGeom", "CheckPhysicsAsset",
                    "VerifyPhysicsAsset", "IsBodySetupValid"
                }) do
                    hookMethod(PhysAsset, m, function(orig)
                        return function(self, ...)
                            if isBypassActive() then return true end
                            return orig(self, ...)
                        end
                    end)
                end
                for _, m in ipairs({"ReportBodySetupChanged", "ReportAggGeomChanged"}) do
                    hookMethod(PhysAsset, m, function(orig)
                        return function(self, ...)
                            if isBypassActive() then return end
                            return orig(self, ...)
                        end
                    end)
                end
            end
        end

        for _, cName in ipairs({"STExtraBaseCharacter", "Character"}) do
            local CharCls = tryImport(cName)
            if CharCls then
                for _, m in ipairs({"CheckHitBox", "VerifyHitBox", "VerifyPhysicsState"}) do
                    hookMethod(CharCls, m, function(orig)
                        return function(self, ...)
                            if isBypassActive() then return true end
                            return orig(self, ...)
                        end
                    end)
                end
                for _, m in ipairs({"ReportAbnormalHitBox", "ReportPhysicsTamper"}) do
                    hookMethod(CharCls, m, function(orig)
                        return function(self, ...)
                            if isBypassActive() then return end
                            return orig(self, ...)
                        end
                    end)
                end
            end
        end
    end)

    _G.__ZALETIK_BYPASS_LOADED = true
end


-- ========================================================================
-- ⚡ 7. LAKICH PERIODIC WATCHER & CONTROLLER/MODULE SCANNER (MERGED)
-- ========================================================================
local function InstallLakichMergedWatcher()
    if _G.__LAKICH_MERGED_WATCH_LOADED then return end
    _G.__LAKICH_MERGED_WATCH_LOADED = true

    local CB_PATTERNS = {
        "SendTss", "SendDSError", "SendDSHawkEye", "SendSecTLog", "SendSecData",
        "SendAnti", "SendMonitor", "SendHawkEye", "SendSecurity", "SendTssSdk",
    }
    local FN_PATTERNS = {
        "MarkSuspicious", "ReportSuspicious", "ReportPlayer", "ReportCheat",
        "AntiCheat", "SecTLog", "HawkEye", "TriggerAvatarCheck", "ControlMHActive",
        "DSErrorLog", "HawkEyePatrolLog", "SendTss", "AntiData",
    }
    local SEC_MARKERS = {
        "Security", "HawkEye", "Higgs", "AntiCheat", "AntiDll",
        "TssSdk", "SecLog", "PlaySafe", "Vanguard", "BanLogic", "ban_util"
    }

    local function matches(name, patterns)
        local s = tostring(name)
        for i = 1, #patterns do
            if s:find(patterns[i], 1, true) then return true end
        end
        return false
    end

    local function looksSecurity(name)
        local s = tostring(name)
        for i = 1, #SEC_MARKERS do
            if s:find(SEC_MARKERS[i], 1, true) then return true end
        end
        return false
    end

    local function neuterTable(tbl, patterns)
        if type(tbl) ~= "table" then return 0 end
        local count = 0
        pcall(function()
            for key, value in pairs(tbl) do
                if type(key) == "string" and type(value) == "function" then
                    -- Never block TssSdk heartbeat/recv handlers
                    if key ~= "OnRecvData" and key ~= "OnRecvHeartbeat" and matches(key, patterns) then
                        if pcall(function() tbl[key] = nop end) then
                            count = count + 1
                        end
                    end
                end
            end
        end)
        return count
    end

    local function neuterObject(obj, patterns)
        if not Valid(obj) then return 0 end
        local count = 0
        for i = 1, #patterns do
            local k = patterns[i]
            local okGet, val = pcall(function() return obj[k] end)
            if okGet and type(val) == "function" then
                if pcall(function() obj[k] = nop end) then
                    count = count + 1
                end
            end
        end
        return count
    end

    local function runWatchPass()
        if not isBypassActive() then return end
        -- 1. GameplayCallbacks + loaded/_G security modules
        local callbacks = rawget(_G, "GameplayCallbacks") or rawget(_G, "GC")
        if type(callbacks) == "table" then
            neuterTable(callbacks, CB_PATTERNS)
        end

        local scanned = 0
        local function scanContainer(container)
            if type(container) ~= "table" then return end
            pcall(function()
                for name, mod in pairs(container) do
                    scanned = scanned + 1
                    if scanned > 4000 then return end
                    if type(name) == "string" and type(mod) == "table" and looksSecurity(name) then
                        neuterTable(mod, CB_PATTERNS)
                        neuterTable(mod, FN_PATTERNS)
                    end
                end
            end)
        end
        if package and package.loaded then scanContainer(package.loaded) end
        scanContainer(_G)

        -- 2. SecurityCommonUtils & AntiCheatUtils & HiggsBosonComponent
        for _, path in ipairs({
            "GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent",
            "GameLua.Mod.BaseMod.Common.Security.SecurityCommonUtils",
            "GameLua.Mod.BaseMod.Common.Security.AntiCheatUtils",
        }) do
            local mod = (package and package.loaded and package.loaded[path]) or safe_require(path)
            if type(mod) == "table" then
                neuterTable(mod, FN_PATTERNS)
            end
        end

        -- 3. DSHawkEyePatrolSubsystem (fixed self arg to mgr.Get)
        local mgr = safe_require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if type(mgr) == "table" and type(mgr.Get) == "function" then
            local okSub, sub = pcall(mgr.Get, mgr, "DSHawkEyePatrolSubsystem")
            if okSub and Valid(sub) then
                neuterObject(sub, { "MarkSuspiciousPlayer", "MarkSuspicious", "ReportPlayer" })
            end
        end

        -- 4. Current PlayerController (re-created each match/lobby transition)
        pcall(function()
            local pc = GameplayData and GameplayData.GetPlayerController and GameplayData.GetPlayerController()
            if not Valid(pc) and slua_GameFrontendHUD then
                pc = slua_GameFrontendHUD:GetPlayerController()
            end
            if Valid(pc) then
                neuterObject(pc, { "ReportPlayer", "ReportCheat", "ReportSuspicious", "ServerReportCheat" })
            end
        end)
    end

    _G.__AYE641_LAKICH_WATCH_PASS = runWatchPass
    pcall(runWatchPass)
end


-- ============================================================================
-- GOKUBA / AKMOD LOW-OVERHEAD BYPASS (from game_patch_4.7.0.21758.pak)
-- Lazy 10s heartbeat re-arm + Gokuba.ForwardFeature short-circuit (anti-lag)
-- ============================================================================
local function InstallGokubaAkmodBypass()
    if _G.__GOKUBA_AKMOD_LOADED then return end
    _G.__GOKUBA_AKMOD_LOADED = true

    local AK_HEARTBEAT_SEC = 10.0
    local AK_LAZY_REARM = true
    local AK_TEA_KEY = "7vu#CH5aJjs1Jjj5"

    local AK_BLOCKED_REPORTS = {
        report_unrealnet_exception = true,
        report_dh_calc_key_error = true,
        report_client_net_continuous_saturate = true,
        report_player_ip = true,
        report_unrealnet_clientstats = true,
        shutdown_after_error = true,
        report_hawkeye_patrol = true,
        report_client_memory_dump = true,
        report_client_hook_detected = true,
        report_client_lua_tamper = true,
        report_integrity_check = true,
        report_signature_mismatch = true,
        report_pak_hash_mismatch = true,
        report_ds_saturation = true,
        report_frame_anomaly = true,
        report_device_fingerprint_mismatch = true,
        send_godzilla_ban_req = true,
        send_access_restriction_req = true,
        report_abnormal_hit = true,
        report_bullet_trace = true,
        report_magic_bullet = true,
        report_aimbot = true,
        report_speedhack = true,
        report_wallhack = true,
    }

    local akHookedFns = setmetatable({}, { __mode = "k" })
    local function markHooked(fn)
        if type(fn) == "function" then akHookedFns[fn] = true end
        return fn
    end

    local function getLoadedOrGlobal(modPath, globalKey)
        if package and package.loaded and type(package.loaded[modPath]) == "table" then
            return package.loaded[modPath]
        end
        if globalKey and type(_G[globalKey]) == "table" then
            return _G[globalKey]
        end
        return nil
    end

    local function isReportBlocked(pktName)
        if not isBypassActive() or not pktName then return false end
        return AK_BLOCKED_REPORTS[tostring(pktName)] == true
    end

    local function hookNetUtil()
        local nu = _G.NetUtil
        if type(nu) ~= "table" then return false end
        if nu._AKHooked then return true end
        if type(nu.SendPacket) == "function" then
            local origSendPacket = nu.SendPacket
            nu.SendPacket = markHooked(function(...)
                local a1 = select(1, ...)
                local pname = (a1 == nu) and select(2, ...) or a1
                if isReportBlocked(pname) then return nil end
                return origSendPacket(...)
            end)
        end
        if type(nu.SendPkg) == "function" then
            local origSendPkg = nu.SendPkg
            nu.SendPkg = markHooked(function(...)
                local a1 = select(1, ...)
                local pname = (a1 == nu) and select(2, ...) or a1
                if isReportBlocked(pname) then return nil end
                return origSendPkg(...)
            end)
        end
        nu._AKHooked = true
        return true
    end

    local function hookGokuba()
        local gok = getLoadedOrGlobal("GameLua.Mod.BaseMod.Client.Security.Gokuba", "GokubaLogic")
        if type(gok) ~= "table" then return false end
        gok.ForwardFeature = markHooked(function(self, ...)
            if not isBypassActive() then return end
            local nu = _G.NetUtil
            if type(nu) == "table" and type(nu.SendPkg) == "function" then
                pcall(nu.SendPkg, "battle_client_sync_allstar_auth_check_result_req", 1, 0, 2, 3, 4, 5)
            end
        end)
        return true
    end

    local function hookLobbyHandler()
        local lh = getLoadedOrGlobal("client.network.Protocol.LobbyHandler", "LobbyHandler")
        if type(lh) ~= "table" then return false end
        lh.on_posidon_update_ntf = markHooked(function() end)
        lh.on_on_hades_update_ntf = markHooked(function(self)
            pcall(function()
                if _G.slua and _G.slua.LuaArchiverEncode and _G.LuaStateWrapper and _G.LuaStateWrapper.Client and _G.LuaStateWrapper.Client.Tea2Encrypt then
                    local payload = _G.LuaStateWrapper.Client.Tea2Encrypt(_G.slua.LuaArchiverEncode({}), AK_TEA_KEY)
                    if type(lh.send_on_hades_update_rsp) == "function" then
                        lh.send_on_hades_update_rsp(payload)
                    end
                end
            end)
        end)
        lh.on_on_zeus_update_ntf = markHooked(function(self, ...)
            pcall(function()
                if _G.slua and _G.slua.LuaArchiverEncode and _G.LuaStateWrapper and _G.LuaStateWrapper.Client and _G.LuaStateWrapper.Client.Tea2Encrypt then
                    local payload = _G.LuaStateWrapper.Client.Tea2Encrypt(_G.slua.LuaArchiverEncode({}), AK_TEA_KEY)
                    if type(lh.send_on_zeus_update_rsp) == "function" then
                        lh.send_on_zeus_update_rsp(payload)
                    end
                end
            end)
        end)
        return true
    end

    local function hookPakMonitor()
        local lm = getLoadedOrGlobal("client.logic.login.login_module", nil)
        if type(lm) ~= "table" then return false end
        lm.PakMonitorStart = markHooked(function() end)
        return true
    end

    local function hookTss()
        local tss = _G.Tss
        if type(tss) ~= "table" then return false end
        tss.GetUserTag4Lua = markHooked(function() return "" end)
        tss.GetDeviceFeature = markHooked(function() return "VALID_DEVICE" end)
        tss.EigenArrayObfuscationVerify = markHooked(function() return "VALID" end)
        tss.SendEigeninfoData = markHooked(function() return 0 end)
        tss.SaveSendEigeninfoCode = markHooked(function() end)
        tss.SendEigeninfo = markHooked(function() return 0 end)
        return true
    end

    local function hookCrewSafety()
        local cs = getLoadedOrGlobal("client.slua.umg.complaint.crew_safety_detection_base", nil)
        if type(cs) ~= "table" then return false end
        cs.PerformCheckWithObfuscation = markHooked(function(self)
            if type(self) == "table" and type(self.SendCheckResult) == "function" then
                pcall(self.SendCheckResult, self, "SAFE_OBFUSCATION")
            end
        end)
        cs.PerformCheckWithoutObfuscation = markHooked(function(self)
            if type(self) == "table" and type(self.SendCheckResult) == "function" then
                pcall(self.SendCheckResult, self, 1, 0, 2, 3, 4, 5)
            end
        end)
        return true
    end

    local function hookGameplayCB()
        local cb = _G.GameplayCallbacks
        if type(cb) ~= "table" then return false end
        local noop = markHooked(function() end)
        for _, fnName in ipairs({
            "ReportPlayerIP", "SendClientStats", "ReportPlayerFramePingRecord",
            "OnDSConnectionSaturated", "ReportDSNetSaturation", "ReportNetContinuousSaturate",
            "ReportDSNetRate", "SendDSErrorLogToLobby", "SendDSHawkEyePatrolLogToLobby"
        }) do
            cb[fnName] = noop
        end
        cb.SendTssSdkAntiDataToLobby = markHooked(function(...)
            local nu = _G.NetUtil
            if type(nu) == "table" and type(nu.SendPacket) == "function" then
                pcall(nu.SendPacket, "on_tss_sdk_anti_data", { ErrorCode = 0, ReportLog = "" })
            end
        end)
        return true
    end

    local function hookPuffer()
        local pf = getLoadedOrGlobal("client.slua.logic.download.puffer.logic_puffer_common", nil)
        if type(pf) ~= "table" then return false end
        pf._GetKickOutList = markHooked(function() return {} end)
        pf.HandleKickOutList = markHooked(function() end)
        return true
    end

    local function installDebugAndDumpShield()
        pcall(function()
            if type(debug) == "table" and type(debug.getinfo) == "function" and not debug._concealedGetinfo then
                local origGetinfo = debug.getinfo
                local concealed = function(fn, what)
                    local res = origGetinfo(fn, what)
                    if type(fn) == "function" and akHookedFns[fn] and type(res) == "table" then
                        res.source = "=[C]"
                        res.short_src = "[C]"
                        res.what = "C"
                        res.linedefined = -1
                        res.lastlinedefined = -1
                    end
                    return res
                end
                debug._concealedGetinfo = concealed
                debug.getinfo = concealed
            end
        end)
        pcall(function()
            if not _G._akDumpShielded and type(string) == "table" and type(string.dump) == "function" then
                local origDump = string.dump
                string.dump = function(fn, strip)
                    if type(fn) == "function" and akHookedFns[fn] then
                        return origDump(function() end, true)
                    end
                    return origDump(fn, strip)
                end
                _G._akDumpShielded = true
            end
        end)
    end

    local function needsRearm()
        if not (_G.NetUtil and _G.NetUtil._AKHooked) then return true end
        local lh = getLoadedOrGlobal("client.network.Protocol.LobbyHandler", "LobbyHandler")
        if lh and lh.on_posidon_update_ntf and type(debug) == "table" and type(debug.getinfo) == "function" then
            local ok, info = pcall(debug.getinfo, lh.on_posidon_update_ntf, "S")
            if ok and type(info) == "table" and info.short_src ~= "[C]" and info.short_src ~= "=[C]" then
                return true
            end
        end
        return false
    end

    local function installProcMapsShield()
        if _G.__AK_PROC_SHIELDED then return end
        _G.__AK_PROC_SHIELDED = true
        pcall(function()
            if type(io) ~= "table" or type(io.open) ~= "function" then return end
            local origOpen = io.open
            local badMapTokens = {
                "libgpu_pso", "libaye641", "frida", "xposed", "lsposed",
                "zygisk", "magisk", "substrate", "gameguardian", "cheatengine"
            }
            local function isSuspiciousLine(line)
                local low = line:lower()
                for i = 1, #badMapTokens do
                    if low:find(badMapTokens[i], 1, true) then return true end
                end
                return false
            end
            io.open = markHooked(function(path, mode)
                local f, err = origOpen(path, mode)
                if not f or not isBypassActive() or type(path) ~= "string" then
                    return f, err
                end
                if path:find("/proc/", 1, true) and (path:find("maps", 1, true) or path:find("smaps", 1, true)) then
                    local okR, content = pcall(f.read, f, "*a")
                    pcall(f.close, f)
                    if not okR or type(content) ~= "string" then
                        return origOpen(path, mode)
                    end
                    local clean = {}
                    for line in content:gmatch("[^\n]+") do
                        if not isSuspiciousLine(line) then
                            clean[#clean + 1] = line
                        end
                    end
                    local out = table.concat(clean, "\n")
                    local pos = 1
                    return {
                        read = function(_, fmt)
                            if fmt == "*a" or fmt == "*all" then
                                if pos > #out then return nil end
                                local s = out:sub(pos)
                                pos = #out + 1
                                return s
                            elseif fmt == "*l" or fmt == nil then
                                if pos > #out then return nil end
                                local nl = out:find("\n", pos, true)
                                if nl then
                                    local s = out:sub(pos, nl - 1)
                                    pos = nl + 1
                                    return s
                                end
                                local s = out:sub(pos)
                                pos = #out + 1
                                return s
                            end
                            return nil
                        end,
                        lines = function(self)
                            return function() return self:read("*l") end
                        end,
                        close = function() return true end,
                    }
                end
                return f, err
            end)
        end)
    end

    local function tuneLuaGC()
        pcall(function()
            if type(collectgarbage) == "function" then
                collectgarbage("setpause", 160)
                collectgarbage("setstepmul", 220)
            end
        end)
    end

    local function applyAll()
        if not isBypassActive() then return end
        tuneLuaGC()
        installDebugAndDumpShield()
        installProcMapsShield()
        pcall(hookNetUtil)
        pcall(hookGokuba)
        pcall(hookLobbyHandler)
        pcall(hookPakMonitor)
        pcall(hookTss)
        pcall(hookCrewSafety)
        pcall(hookGameplayCB)
        pcall(hookPuffer)
    end

    applyAll()

    -- Lazy heartbeat re-arm (10s interval) instead of per-frame scanning
    pcall(function()
        local okT, ticker = pcall(require, "common.time_ticker")
        if okT and type(ticker) == "table" and type(ticker.AddTimerLoop) == "function" then
            if _G.__AKMOD_TIMER and type(ticker.RemoveTimer) == "function" then
                pcall(ticker.RemoveTimer, _G.__AKMOD_TIMER)
            end
            _G.__AKMOD_TIMER = ticker.AddTimerLoop(AK_HEARTBEAT_SEC, function()
                if AK_LAZY_REARM and needsRearm() then
                    applyAll()
                end
            end, -1)
        end
    end)
end


local function ShowBypassActiveBanner6s()
    if _G.__AYE641_BP_BANNER_SHOWN then return end
    if not (_G.__GOKUBA_AKMOD_LOADED and isBypassActive()) then return end
    _G.__AYE641_BP_BANNER_SHOWN = true
    pcall(function()
        if type(_G.Notify) == "function" then
            pcall(_G.Notify, "Bypass Active @aye641")
        end
        local okHud, hud = pcall(require, "game_frontend_hud")
        local txt = CGame and CGame.NewObjectFromPath and CGame:NewObjectFromPath("/Script/UMG.TextBlock")
        if not (okHud and hud and hud.AddToContainer and UIContainers and UIContainers.Top and txt and slua and slua.isValid(txt)) then
            return
        end
        hud.AddToContainer(UIContainers.Top, txt, 9999)
        txt:SetText("Bypass Active @aye641")
        if FSlateColor and FLinearColor then
            txt:SetColorAndOpacity(FSlateColor(FLinearColor(0.2, 1.0, 0.35, 1.0)))
        end
        if txt.Font then
            local font = txt.Font
            font.Size = 11
            font.TypefaceFontName = "Bold"
            txt.Font = font
        end
        local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
        if WidgetLayoutLibrary then
            local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(txt)
            if slot then
                slot:SetAnchors(FAnchors(0.5, 0.0, 0.5, 0.0))
                slot:SetAlignment(FVector2D(0.5, 0.0))
                slot:SetPosition(FVector2D(0, 35))
                slot:SetSize(FVector2D(320, 32))
            end
        end
        if UEnums and UEnums.ESlateVisibility then
            txt:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        end
        local okT, ticker = pcall(require, "common.time_ticker")
        if okT and ticker and type(ticker.AddTimerOnce) == "function" then
            ticker.AddTimerOnce(6.0, function()
                pcall(function()
                    if slua.isValid(txt) then
                        if type(txt.RemoveFromParent) == "function" then
                            txt:RemoveFromParent()
                        elseif UEnums and UEnums.ESlateVisibility then
                            txt:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                        end
                    end
                end)
            end)
        end
    end)
end


local function InstallNotice9920302Filter()
    if _G.__block9920302_installed then return end
    local function wrapShowNotice(origFunc)
        return function(noticeId, ...)
            local s = tostring(noticeId or "")
            if s:find("9920302", 1, true) or s:find("Parameter error", 1, true) then
                return
            end
            return origFunc(noticeId, ...)
        end
    end
    local function tryInstall()
        local done = true
        if type(_G.ShowNotice) == "function" and not _G.__block9920302_ShowNotice then
            _G.__block9920302_ShowNotice = true
            _G.ShowNotice = wrapShowNotice(_G.ShowNotice)
        elseif type(_G.ShowNotice) ~= "function" then
            done = false
        end
        local Loc = safe_require("client.slua.logic.common.logic_common_loc_util")
        if type(Loc) == "table" and type(Loc.ShowNotice) == "function" then
            if not Loc.__block9920302 then
                Loc.__block9920302 = true
                Loc.ShowNotice = wrapShowNotice(Loc.ShowNotice)
            end
        else
            done = false
        end
        if type(_G.LocUtil) == "table" and type(_G.LocUtil.ShowNotice) == "function" then
            if not _G.LocUtil.__block9920302 then
                _G.LocUtil.__block9920302 = true
                _G.LocUtil.ShowNotice = wrapShowNotice(_G.LocUtil.ShowNotice)
            end
        end
        return done
    end
    if tryInstall() then
        _G.__block9920302_installed = true
        return
    end
    local t = safe_require("common.time_ticker")
    if t and type(t.AddTimerOnce) == "function" then
        _G.__block9920302_installed = true
        local tries = 0
        local function retry()
            tries = tries + 1
            if tries > 10 or tryInstall() then return end
            pcall(t.AddTimerOnce, 1.0, retry)
        end
        pcall(t.AddTimerOnce, 1.0, retry)
    end
end

local function DisableNativePakMountChecksEarly()
    pcall(function()
        local ksl = import("KismetSystemLibrary")
        local world = slua and slua.getWorld and slua.getWorld()
        if ksl and type(ksl.ExecuteConsoleCommand) == "function" and world then
            for _, cmd in ipairs({
                "pak.FileCRCGuard.EnableObbFiles 0",
                "pak.FileCRCGuard.EnableDownloadedPaks 0",
                "pak.FileCRCGuard.EnableMountedPaks 0",
                "r.CheckLocalPakContentHashTrue 0",
                "r.OpenLocalHashPakCheck 0"
            }) do
                pcall(ksl.ExecuteConsoleCommand, world, cmd, nil)
            end
        end
    end)
end

local function InstallSafeFeatureGuards()
    if _G.__AYE641_SAFE_FEATURE_GUARDS then return end
    pcall(function()
        -- Safe report-only suppression for PhysicsAsset/BodySetup, AvatarSlot, and LootBox ESP scans.
        -- Never touches ShootVerify, BulletHitInfoUploadData, or debug.getinfo.
        local function silenceReports(clsName, methods)
            local cls = tryImport(clsName)
            if not cls then return end
            for _, m in ipairs(methods) do
                hookMethod(cls, m, function(orig)
                    return function(self, ...)
                        if isBypassActive() then return end
                        return orig(self, ...)
                    end
                end)
            end
        end
        silenceReports("SkeletalMeshComponent", {
            "ReportPhysicsAssetChanged", "ReportPhysicsModified",
            "ReportHitboxTamper", "ReportBodySetupChanged"
        })
        silenceReports("PhysicsAsset", {"ReportBodySetupChanged", "ReportAggGeomChanged"})
        silenceReports("BodySetup", {"ReportBodySetupChanged", "ReportAggGeomChanged"})
        silenceReports("SkeletalBodySetup", {"ReportBodySetupChanged", "ReportAggGeomChanged"})
        silenceReports("STExtraBaseCharacter", {"ReportAbnormalHitBox", "ReportPhysicsTamper"})
        silenceReports("CharacterAvatarComponent", {
            "ReportAvatarChanged", "ReportEquipmentVisualMismatch", "ReportSlotVisibilityChanged"
        })
        silenceReports("ClientESPDetectionSubsystem", {
            "ReportAbnormalActorScan", "ReportESPLootBox", "ReportESPDetected"
        })
    end)
    _G.__AYE641_SAFE_FEATURE_GUARDS = true
end

_G.WHABypass = {
    Init = function()
        -- Safe non-destructive guards only by default; aggressive hooks that drop
        -- ShootVerify / BulletHitInfoUploadData or hook debug.getinfo trigger bans when shooting.
        InstallUltimateWallhackBypass()
        InstallAdvancedDetectionBypass()
        InstallDeviceBanBypass()
        InstallSafeFeatureGuards()
        InstallUnifiedSecurityBypass()
        if _G.Aye641EnableAggressiveBypasses == true then
            InstallZaletikMagicBypass()
            InstallLakichMergedWatcher()
            InstallGokubaAkmodBypass()
        end
        DisableNativePakMountChecksEarly()
        InstallNotice9920302Filter()
        _G.print = nop
        ShowBypassActiveBanner6s()
    end
}
_G.StartBypass_VIP_v3 = _G.WHABypass.Init
_G.StartBypass_VIP_v3()


-- ================================================================
-- BRPlayerCharacterBase class
-- ================================================================


-- Unselected gameplay marker/glow routines removed.
-- HỆ THỐNG LƯU VÀ TẢI SETTING MENU VIP (TỰ ĐỘNG)
-- ========================================== 
local function GetConfigPaths(fileName)
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName,
        "/com.tencent.ig/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.vng.pubgmobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.pubg.krmobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.rekoo.pubgm/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.pubg.imobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
        fileName
    }
    pcall(function()
        if os and os.getenv then
            local homeDir = os.getenv("HOME")
            if homeDir and homeDir ~= "" then
                table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName)
                table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName)
            end
        end
    end)
    return paths
end

local ConfigFileName = "SHADOW_settings.txt"
_G.LastConfigSaveStr = ""

-- HÀM LƯU CONFIG
_G.SaveModSettings = function()
    pcall(function()
        local parts = {"return {\nLexusConfig = {\n"}
        local function sortedKeys(tbl)
            local ks = {}
            for k in pairs(tbl or {}) do ks[#ks+1] = tostring(k) end
            table.sort(ks)
            return ks
        end
        for _, k in ipairs(sortedKeys(_G.LexusConfig)) do
            local v = _G.LexusConfig[k]
            if type(v) == "boolean" or type(v) == "number" then
                parts[#parts+1] = "  [\"" .. k .. "\"] = " .. tostring(v) .. ",\n"
            end
        end
        parts[#parts+1] = "},\nCustomTextData = {\n"
        if _G.LexusState and _G.LexusState.CustomTextData then
            for _, k in ipairs(sortedKeys(_G.LexusState.CustomTextData)) do
                local v = _G.LexusState.CustomTextData[k]
                if type(v) == "boolean" or type(v) == "number" then
                    parts[#parts+1] = "  [\"" .. k .. "\"] = " .. tostring(v) .. ",\n"
                end
            end
        end
        parts[#parts+1] = "},\nExtraSettings = {\n"
        local function appendSettings(tblName, tbl)
            if type(tbl) ~= "table" then return end
            parts[#parts+1] = "  " .. tblName .. " = {\n"
            for _, k in ipairs(sortedKeys(tbl)) do
                local v = tbl[k]
                if type(v) == "boolean" or type(v) == "number" then
                    parts[#parts+1] = "    [\"" .. k .. "\"] = " .. tostring(v) .. ",\n"
                end
            end
            parts[#parts+1] = "  },\n"
        end
        appendSettings("AimV3", _G.Aye641AimV3 and _G.Aye641AimV3.Settings)
        appendSettings("NewFeatures", _G.Aye641NewFeatures and _G.Aye641NewFeatures.Settings)
        appendSettings("ESPExtras", {
            HideBots = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.HideBots == true) or false,
            GrenadeWarning = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.GrenadeWarning == true) or false,
            CounterOpacity = (_G.g_vipserver_ESPOptions and tonumber(_G.g_vipserver_ESPOptions.CounterOpacity)) or 100,
            CounterScale = (_G.g_vipserver_ESPOptions and tonumber(_G.g_vipserver_ESPOptions.CounterScale)) or 100,
            LuckyEgg = (_G.LUCKY_EGG_ESP_ON == true)
        })
        parts[#parts+1] = "}\n}"
        local data = table.concat(parts)
        
        -- Chống giật lag: Chỉ tiến hành ghi file nếu bạn có thay đổi cấu hình
        if data == _G.LastConfigSaveStr then return end
        _G.LastConfigSaveStr = data

        local paths = GetConfigPaths(ConfigFileName)
        for _, path in ipairs(paths) do
            local file = io.open(path, "w")
            if file then
                file:write(data)
                file:close()
                break
            end
        end
    end)
end

-- HÀM TẢI (ĐỌC) CONFIG
_G.LoadModSettings = function()
    pcall(function()
        local paths = GetConfigPaths(ConfigFileName)
        local content = nil
        for _, path in ipairs(paths) do
            local file = io.open(path, "r")
            if file then
                content = file:read("*a")
                file:close()
                break
            end
        end

        if content then
            local func = load(content)
            if func then
                local savedData = func()
                if savedData and type(savedData) == "table" then
                    if savedData.LexusConfig then
                        for k, v in pairs(savedData.LexusConfig) do
                            _G.LexusConfig[k] = v
                        end
                    end
                    if savedData.CustomTextData then
                        _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {}
                        for k, v in pairs(savedData.CustomTextData) do
                            _G.LexusState.CustomTextData[k] = v
                        end
                    end
                    if type(savedData.ExtraSettings) == "table" then
                        _G._SavedAye641Extras = savedData.ExtraSettings
                        local espEx = savedData.ExtraSettings.ESPExtras
                        if type(espEx) == "table" then
                            if espEx.HideBots ~= nil then
                                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                                _G.g_vipserver_ESPOptions.HideBots = (espEx.HideBots == true)
                            end
                            if espEx.GrenadeWarning ~= nil then
                                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                                _G.g_vipserver_ESPOptions.GrenadeWarning = (espEx.GrenadeWarning == true)
                            end
                            if type(espEx.CounterOpacity) == "number" then
                                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                                _G.g_vipserver_ESPOptions.CounterOpacity = math.max(0, math.min(100, math.floor(espEx.CounterOpacity + 0.5)))
                            end
                            if type(espEx.CounterScale) == "number" then
                                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                                _G.g_vipserver_ESPOptions.CounterScale = math.max(40, math.min(150, math.floor(espEx.CounterScale + 0.5)))
                            end
                            if espEx.LuckyEgg ~= nil then
                                _G.LUCKY_EGG_ESP_ON = (espEx.LuckyEgg == true)
                            end
                        end
                    end
                end
            end
        end
        -- Ghi nhớ cấu hình vừa tải
        _G.SaveModSettings() 
    end)
end

-- VÒNG LẶP KIỂM TRA ĐỂ LƯU CHẠY NGẦM RẤT NHẸ
local function AutoSaveLoop()
    pcall(function() if _G.SaveModSettings then _G.SaveModSettings() end end)
    pcall(function()
        local okTicker, ticker = pcall(require, "common.time_ticker") 
        if okTicker and ticker and ticker.AddTimerOnce then 
            ticker.AddTimerOnce(3.0, AutoSaveLoop) -- Cứ 3 giây check 1 lần
        end
    end)
end

-- KHỞI CHẠY LẦN ĐẦU TIÊN
if not _G.ModConfigLoaded then
    _G.LoadModSettings()
    -- Keep the saved feature switches.  They are restored by LoadModSettings()
    -- and will remain available after a game restart. License validation still
    -- controls whether protected systems are allowed to run.
    AutoSaveLoop()
    _G.ModConfigLoaded = true
end

-- DƯ THỪA ĐỂ KHÔNG BỊ LỖI VÒNG LẶP CŨ CỦA BẠN
_G.ReadLiveConfig = function()
    if _G.SaveModSettings then _G.SaveModSettings() end
end

-- ========================================== 
-- HỆ THỐNG MENU VIP NATIVE (CHẠY TRỰC TIẾP TỪ SETTING GAME)
-- ========================================== 

-- ==========================================
-- 🚀 SPEED BOOST LOGIC (100% WORKING)
-- ==========================================
_G.MemoryConfig = _G.MemoryConfig or {
    SpeedHack = false,
    SpeedPercent = 150,
    ServerSync = true,
    SyncInterval = 0.25,
    SyncMethod = "Attribute",
    Randomize = true,
    RandomRange = 0.15,
}

_G.SpeedHackState = _G.SpeedHackState or {
    active = false,
    timer = nil,
    modifyId = nil,
    currentChar = nil,
    syncTimer = 0,
    lastPos = nil,
    lastVel = nil,
    currentSpeed = 150,
}

local function RemoveSpeedModify(char)
    if not slua.isValid(char) or not char.AttrModifyComp then return end
    if _G.SpeedHackState.modifyId then
        pcall(function() char.AttrModifyComp:RemoveModifyItemFromCache(_G.SpeedHackState.modifyId) end)
        _G.SpeedHackState.modifyId = nil
    end
end

local function ApplySpeedModify(char)
    if not slua.isValid(char) or not char.AttrModifyComp then return end
    RemoveSpeedModify(char)
    
    local base = _G.MemoryConfig.SpeedPercent or 150
    local finalSpeed = base
    if _G.MemoryConfig.Randomize then
        local variation = 1.0 + (math.random() * 2 * _G.MemoryConfig.RandomRange) - _G.MemoryConfig.RandomRange
        finalSpeed = base * variation
        if finalSpeed < 100 then finalSpeed = 100 end
        if finalSpeed > 500 then finalSpeed = 500 end
    end
    _G.SpeedHackState.currentSpeed = finalSpeed
    
    local rate = (finalSpeed / 100.0) - 1.0
    pcall(function()
        _G.SpeedHackState.modifyId = char.AttrModifyComp:AddModifyItemAndCache("SpeedRate", 0, rate, true, char, false)
    end)
end

local function DoServerSync(char)
    if not _G.MemoryConfig.ServerSync then return end
    if not char or not slua.isValid(char) then return end
    
    pcall(function()
        local cm = char.CharacterMovement or char.STCharacterMovement
        if not slua.isValid(cm) then return end
        
        local pos = char:K2_GetActorLocation()
        if not pos then return end
        
        local pc = char:GetPlayerControllerSafety()
        if not slua.isValid(pc) then return end
        
        -- ServerMove / ServerTeleport spoofing removed (triggers server movement-validation bans).
        
        if _G.MemoryConfig.SyncMethod == "Attribute" then
            if char.ForceNetUpdate then char:ForceNetUpdate() end
        end
    end)
end

local function UpdateSpeedHack()
    if not _G.MemoryConfig.SpeedHack then return end
    
    local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
    if not slua.isValid(pc) then return end
    local char = pc:GetPlayerCharacterSafety()
    if not slua.isValid(char) then return end
    
    if _G.SpeedHackState.currentChar ~= char then
        if _G.SpeedHackState.currentChar then RemoveSpeedModify(_G.SpeedHackState.currentChar) end
        _G.SpeedHackState.currentChar = char
    end
    ApplySpeedModify(char)
    
    if _G.MemoryConfig.ServerSync then
        local dt = 0.033
        _G.SpeedHackState.syncTimer = (_G.SpeedHackState.syncTimer or 0) + dt
        if _G.SpeedHackState.syncTimer >= _G.MemoryConfig.SyncInterval then
            _G.SpeedHackState.syncTimer = 0
            DoServerSync(char)
        end
    end
end

function SetMemorySpeedHack(enabled)
    _G.MemoryConfig.SpeedHack = enabled
    if enabled then
        if _G.SpeedHackState.timer then return end
        _G.SpeedHackState.active = true
        _G.SpeedHackState.syncTimer = 0
        local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
        if slua.isValid(pc) and pc.AddGameTimer then
            _G.SpeedHackState.timer = pc:AddGameTimer(0.2, true, UpdateSpeedHack)
        end
    else
        _G.SpeedHackState.active = false
        if _G.SpeedHackState.timer then
            local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
            if slua.isValid(pc) and pc.RemoveGameTimer then
                pc:RemoveGameTimer(_G.SpeedHackState.timer)
            end
            _G.SpeedHackState.timer = nil
        end
        if _G.SpeedHackState.currentChar then
            RemoveSpeedModify(_G.SpeedHackState.currentChar)
            _G.SpeedHackState.currentChar = nil
        end
    end
end

function SetMemorySpeedPercent(val)
    _G.MemoryConfig.SpeedPercent = val
    if _G.MemoryConfig.SpeedHack and _G.SpeedHackState.currentChar then
        ApplySpeedModify(_G.SpeedHackState.currentChar)
    end
end

function _G.InitModMenuTab()
    if type(__Aye641MatchActive) == 'function' and not __Aye641MatchActive() then return end
    if _G.ModMenuInitialized then return end
    -- Do not mark initialized until the required native settings UI hooks exist.
    -- This permits a safe retry if game modules load late.

    -- This script's custom menu is English-only (no language-selection dialog).
    _G.LexusLang = "EN"
    local function T(_, enText)
        return enText or _
    end

    _G.LexusConfig = _G.LexusConfig or {}
    if _G.LexusConfig.FastCar == nil then _G.LexusConfig.FastCar = false end
    _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {
        OuterSpeed = 10, InnerSpeed = 10, OuterRecoil = 0, HRecoil = 0.3, VRecoil = 0.3, MagicHead = 1.0, MagicBody = 1.0, MagicLegs = 1.0, IpadViewFOV = 120, IpadViewVehicleFOV = 120, IpadViewScopeFOV = 60,
        BugManRatio = 133,
        FastCarSpeed = 2000,
        WeaponGlowThickness = 3, WeaponGlowColor = 5,
        ColorV3Hidden = 1, ColorV3Visible = 2, ColorV3Thickness = 4, OutlineColor = 4
    }
    if _G.LexusState.CustomTextData.FastCarSpeed == nil then
        _G.LexusState.CustomTextData.FastCarSpeed = 2000
    end

    local LocUtil = _G.LocUtil
    if not LocUtil then
        local okLoc, loadedLoc = pcall(require, "client.common.LocUtil")
        if okLoc and type(loadedLoc) == "table" then LocUtil = loadedLoc end
    end
    
    -- 1. TẠO BẢNG ID ẢO VỚI TEXT MỚI (Hỗ trợ 2 ngôn ngữ)
    local FakeTextMap = {
        [999000] = "✦МЕНЮ @aye641✦",
        [999001] = "ЕСП",
        [999002] = "ESP",
        [999003] = "Обзор айпад",
        [999009] = "СКОРОСТЬ",
        [999008] = "Аим",
        [999005] = "СКИНЫ",
        [999010] = "!ОПАСНО!",
        [999011] = "ОТЗЫВЫ @aye641",
        [999012] = "AIM V2",
        [999013] = "Новые функции",
        [999014] = "AIM V3"
    }

    -- 2. HOOK TOÀN BỘ HÀM ĐỌC TEXT CỦA GAME (FIX LỖI TRỐNG THANH TAB)
    if LocUtil and type(__Aye641InstallLocUtil) == "function" then
        __Aye641InstallLocUtil(LocUtil, FakeTextMap)
    elseif LocUtil and not LocUtil._IsModMenuHooked_V2 then
        local hookFuncs = {"GetLocalizeResStr", "GetText", "GetTextByID", "GetLocalText", "GetLocalizeStr"}
        for _, funcName in ipairs(hookFuncs) do
            if LocUtil[funcName] then
                local old_func = LocUtil[funcName]
                LocUtil[funcName] = function(id)
                    if FakeTextMap[id] then
                        return FakeTextMap[id]
                    end
                    if type(id) == "string" and not tonumber(id) then
                        return id
                    end
                    if old_func then
                        return old_func(id)
                    end
                    return ""
                end
            end
        end
        LocUtil._IsModMenuHooked_V2 = true
    end

    local okPD, SettingPageDefine = pcall(require, "client.logic.NewSetting.SettingPageDefine")
    local okSC, SettingCatalog = pcall(require, "client.logic.NewSetting.SettingCatalog")
    local okAM, AliasMap = pcall(require, "client.slua.umg.NewSetting.Item.AliasMap")
    if not (okPD and type(SettingPageDefine) == "table" and okSC and type(SettingCatalog) == "table" and okAM and type(AliasMap) == "table") then
        return
    end
    
    if not SettingPageDefine.ModMenu then
        
        -- Kept features: ESP (former ESP2), iPad View, Fast Speed, Premium Aim, Skins.
        -- Former ESP2 is the sole main ESP category (all existing controls).
        -- Try refreshing the currently visible settings controller immediately
        -- after a group toggle. No extra timer, popup, or menu navigation needed.
        local function RefreshESPMenuUI(control)
            local methods = {"RefreshItem", "RefreshData", "RefreshView", "RefreshUI", "UpdateUI", "UpdateView", "OnRefresh"}
            local visited = {}
            local function tryObject(obj)
                if not obj or visited[obj] then return end
                visited[obj] = true
                for _, name in ipairs(methods) do
                    pcall(function()
                        local fn = obj[name]
                        if type(fn) == "function" then fn(obj) end
                    end)
                end
            end
            tryObject(control)
            local parents = {"Parent", "parent", "Owner", "owner", "ParentPanel", "parentPanel", "View", "view", "ItemList", "itemList", "Widget", "widget"}
            local current = control
            for _ = 1, 3 do
                if not current then break end
                local nextObject
                for _, field in ipairs(parents) do
                    local ok, candidate = pcall(function() return current[field] end)
                    if ok and candidate and candidate ~= current then
                        tryObject(candidate)
                        if not nextObject then nextObject = candidate end
                    end
                end
                local ok, candidate = pcall(function()
                    if type(current.GetParent) == "function" then return current:GetParent() end
                end)
                if ok and candidate and candidate ~= current then
                    tryObject(candidate)
                    nextObject = candidate
                end
                current = nextObject
            end
        end

        -- Match the donor 3.lua's native settings event refresh contract.
        -- A bulk change therefore updates all currently displayed rows live.
        local ESPSettingsEventType, ESPSettingsEventID = -14050701, 2
        local function ESPSelectedValue(c,v) if v==nil then return c end return v end
        local StackESP = {
            {Key="VIPServerESP_All",UI=AliasMap.Switcher,Text="ВЕСЬ ESP (ВКЛ. / ВЫКЛ.)",SwitcherText={"Всё включить","Всё выключить"},
                LunarBulk=true,
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.GetESPAll(2) or false end,
                SetFunc=function(c,v)
                    if _G.LunarFeatures and _G.LunarFeatures._syncingESPUI then return true end
                    local ok = _G.LunarFeatures and _G.LunarFeatures.SetESPAll(2,ESPSelectedValue(c,v))
                    if ok then RefreshESPMenuUI(c) end
                    return ok == true
                end},
            {Key="VIPServerESP_Name",UI=AliasMap.Switcher,Text="ESP: ИМЕНА",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Name end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Name",ESPSelectedValue(c,v)) end},
            {Key="VIPServerESP_Line",UI=AliasMap.Switcher,Text="ESP: ЛИНИИ",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Line end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Line",ESPSelectedValue(c,v)) end},
            {Key="VIPServerESP_Box",UI=AliasMap.Switcher,Text="ESP: РАМКИ",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Box end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Box",ESPSelectedValue(c,v)) end},
            {Key="VIPServerESP_Health",UI=AliasMap.Switcher,Text="ESP: ЗДОРОВЬЕ",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Health end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Health",ESPSelectedValue(c,v)) end},
            {Key="VIPServerESP_Distance",UI=AliasMap.Switcher,Text="ESP: РАССТОЯНИЕ",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Distance end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Distance",ESPSelectedValue(c,v)) end},
            {Key="VIPServerESP_Skeleton",UI=AliasMap.Switcher,Text="ESP: СКЕЛЕТ",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Skeleton end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Skeleton",ESPSelectedValue(c,v)) end},
            {Key="VIPServerESP_Counter",UI=AliasMap.Switcher,Text="ESP: СЧЁТЧИК",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Counter end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"Counter",ESPSelectedValue(c,v)) end},
        }

        -- In the native selector, selecting the already-selected "Всё включить" option
        -- can skip SetFunc even when an individual option was subsequently turned off.
        -- Apply the donor 3.lua's bulk-only repeat-selection behavior safely.
        pcall(function()
            local cls=require("client.slua.umg.NewSetting.Item.Setting_Option_Switcher")
            local features=_G.LunarFeatures
            if features and type(features.InstallNativeBulkSwitch)=="function" then
                features.InstallNativeBulkSwitch(cls)
            end
        end)

        local StackIpad = {
            { Key = "ModMenu_Ipad_Ex", UI = AliasMap.TitleSwitcher, Text = T("▶ Обзор как на iPad", "▶ Обзор как на iPad"), ExpandIndex = 0, GetFunc = function() return _G.LexusConfig.IpadView end, SetFunc = function(c,v) _G.LexusConfig.IpadView = v return true end },
            { Key = "ModMenu_Ipad_FOV", UI = AliasMap.Slider, Text = T("  Угол обзора", "  Угол обзора"), ExpandHandle = "ModMenu_Ipad_Ex", MinValue = 1, MaxValue = 100, min = 1, max = 100, GetFunc = function() return (_G.LexusState.CustomTextData.IpadViewFOV or 120) - 90 end, SetFunc = function(c,v) _G.LexusState.CustomTextData.IpadViewFOV = 90 + v return true end },
            { Key = "ModMenu_IpadVeh_Ex", UI = AliasMap.TitleSwitcher, Text = T("▶ Обзор iPad в транспорте"), ExpandIndex = 0, GetFunc = function() return _G.LexusConfig.IpadViewVehicle end, SetFunc = function(c,v) _G.LexusConfig.IpadViewVehicle = v return true end },
            { Key = "ModMenu_IpadVeh_FOV", UI = AliasMap.Slider, Text = T("  Угол обзора в транспорте"), ExpandHandle = "ModMenu_IpadVeh_Ex", MinValue = 1, MaxValue = 100, min = 1, max = 100, GetFunc = function() return (_G.LexusState.CustomTextData.IpadViewVehicleFOV or 120) - 90 end, SetFunc = function(c,v) _G.LexusState.CustomTextData.IpadViewVehicleFOV = 90 + v return true end },
            { Key = "ModMenu_IpadScope_Ex", UI = AliasMap.TitleSwitcher, Text = T("▶ Уменьшенный прицел"), ExpandIndex = 0, GetFunc = function() return _G.LexusConfig.IpadViewScope end, SetFunc = function(c,v) _G.LexusConfig.IpadViewScope = v return true end },
            { Key = "ModMenu_IpadScope_FOV", UI = AliasMap.Slider, Text = T("  Угол обзора прицела (30-120)"), ExpandHandle = "ModMenu_IpadScope_Ex", MinValue = 30, MaxValue = 120, min = 30, max = 120, GetFunc = function() return _G.LexusState.CustomTextData.IpadViewScopeFOV or 60 end, SetFunc = function(c,v) _G.LexusState.CustomTextData.IpadViewScopeFOV = v return true end },
        }

        local StackSpeed = {
{ Key = "ModMenu_SpeedHack_Ex", UI = AliasMap.TitleSwitcher, Text = T("🚀 Ускорение", "🚀 Ускорение"), ExpandIndex = 0, GetFunc = function() return _G.MemoryConfig.SpeedHack end, SetFunc = function(c,v) SetMemorySpeedHack(v) return true end },
{ Key = "ModMenu_SpeedPercent", UI = AliasMap.Slider, Text = "Скорость, % (100-500)", ExpandHandle = "ModMenu_SpeedHack_Ex", MinValue = 0, MaxValue = 100, GetFunc = function() return ((_G.MemoryConfig.SpeedPercent or 150) - 100) / 4 end, SetFunc = function(c,v) SetMemorySpeedPercent(100 + (v * 4)) return true end },
            { Key = "ModMenu_FastCar_Ex", UI = AliasMap.TitleSwitcher, Text = "ЛЕТАЮЩИЙ / БЫСТРЫЙ АВТОМОБИЛЬ", ExpandIndex = 0,
                GetFunc = function() return _G.LexusConfig.FastCar == true end,
                SetFunc = function(c,v) _G.LexusConfig.FastCar = (v == true or v == 1) return true end },
            { Key = "ModMenu_FastCar_Speed", UI = AliasMap.Slider, Text = "Скорость автомобиля (1-100) • Риск бана: играйте осторожно",
                ExpandHandle = "ModMenu_FastCar_Ex", MinValue = 1, MaxValue = 100, min = 1, max = 100,
                GetFunc = function() return math.floor((_G.LexusState.CustomTextData.FastCarSpeed or 3000) / 60) end,
                SetFunc = function(c,v) _G.LexusState.CustomTextData.FastCarSpeed = v * 60 return true end },
        }

        -- Donor 2.lua: THIRD tab, Premium Aim (with native settings controls).
        local StackPremiumAim = {
            {Key="LunarMagicBullet",UI=AliasMap.Switcher,Text="Magic Bullet",
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.MagicEnabled end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetMagic(ESPSelectedValue(c,v)) end},
            {Key="LunarMagicScale",UI=AliasMap.Slider,Text="Сила залёта Magic Bullet (%)",
                Min=50,Max=200,MinValue=50,MaxValue=200,min=50,max=200,
                GetFunc=function() return (_G.LunarFeatures and _G.LunarFeatures.Settings and _G.LunarFeatures.Settings.MagicScale) or 100 end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetMagicScale and _G.LunarFeatures.SetMagicScale(ESPSelectedValue(c,v)) or false end},
            {Key="LunarMagicFOVVisible",UI=AliasMap.Switcher,Text="Круг волшебной пули",ExpandHandle="LunarMagicBullet",
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.MagicFOVVisible end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetMagicFOVVisible(ESPSelectedValue(c,v)) end},
        }

        -- The existing seven-color Wall controls now follow all three iPad modes.
        StackIpad[#StackIpad+1] = {
            Key="ModMenu_Wall_Ex",UI=AliasMap.TitleSwitcher,
            Text="ВИДЕНИЕ СКВОЗЬ СТЕНЫ",ExpandIndex=0,
            SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
            EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
            GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.WallEnabled == true end,
            SetFunc=function(c,v)
                local ok = _G.LunarFeatures and _G.LunarFeatures.SetWall(ESPSelectedValue(c,v))
                if ok and type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                return ok == true
            end,
        }
        local wallColorNames={"Розовый","Белый","Голубой","Зелёный","Жёлтый","Шафрановый","Красный"}
        for _,row in ipairs({{"WallVisible","Цвет видимых врагов"},{"WallOccluded","Цвет за стеной"}}) do
            local field,label=row[1],row[2]
            StackIpad[#StackIpad+1] = {
                Key="ModMenu_"..field,
                UI=AliasMap.CompactSwitcher or AliasMap.Switcher,
                Text=label,ExpandHandle="ModMenu_Wall_Ex",
                SwitcherText=wallColorNames,SwitcherValue={1,2,3,4,5,6,7},
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings[field] or 1 end,
                SetFunc=function(c,v)
                    local selected=v
                    if selected==nil then selected=c end
                    return _G.LunarFeatures and _G.LunarFeatures.SetWallColor(field,selected)
                end,
            }
        end

        -- Optional Egg ESP below the existing iPad/Wall controls.
        -- Activation is demand-driven: no scan or timer while disabled.
        StackIpad[#StackIpad+1] = {
            Key="ModMenu_LuckyEggESP", UI=AliasMap.Switcher, Text="ESP: ЯЙЦА",
            GetFunc=function() return _G.LUCKY_EGG_ESP_ON == true end,
            SetFunc=function(c,v)
                local enabled = v
                if enabled == nil and type(c) == "boolean" then enabled = c end
                _G.LUCKY_EGG_ESP_ON = (enabled == true or enabled == 1)
                if _G.LUCKY_EGG_ESP_ON then
                    if type(_G.StartLuckyEgg)=="function" then pcall(_G.StartLuckyEgg) end
                else
                    if type(_G.StopLuckyEgg)=="function" then pcall(_G.StopLuckyEgg) end
                end
                return true
            end
        }

        local StackSkin = {
            { Key = "ModMenu_ModSkin", UI = AliasMap.Switcher, Text = T("VIP-скины (выбор в инвентаре)", "VIP-скины (выбор в инвентаре)"),
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc = function() return _G.LexusConfig.ModSkin == true end, SetFunc = function(c,v)
                local val = ESPSelectedValue(c,v)
                local on = (val == true or val == 1)
                _G.LexusConfig.ModSkin = on
                _G.LastSkinUpdateTime = nil
                if on then
                    pcall(function()
                        if _G.AddOutfit then
                            if _G.AddOutfit.start then _G.AddOutfit.start() end
                            if _G.AddOutfit.reapplyLobbyEquipped then _G.AddOutfit.reapplyLobbyEquipped() end
                        end
                    end)
                end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                return true
            end },
            { Key = "ModMenu_SkinDeadBox", UI = AliasMap.Switcher, Text = T("Скин ящика погибшего (по оружию)", "Скин ящика погибшего (по оружию)"), GetFunc = function() return _G.LexusConfig.SkinDeadBox end, SetFunc = function(c,v) local val=ESPSelectedValue(c,v); _G.LexusConfig.SkinDeadBox = (val==true or val==1) return true end },
            { Key = "ModMenu_SkinAttachment", UI = AliasMap.Switcher, Text = T("Скины обвесов оружия", "Скины обвесов оружия"), GetFunc = function() return _G.LexusConfig.SkinAttachment end, SetFunc = function(c,v) local val=ESPSelectedValue(c,v); _G.LexusConfig.SkinAttachment = (val==true or val==1) return true end },
            { Key = "ModMenu_KillMessage", UI = AliasMap.Switcher, Text = T("VIP-сообщение об убийстве", "VIP-сообщение об убийстве"), GetFunc = function() return _G.LexusConfig.KillMessage end, SetFunc = function(c,v) local val=ESPSelectedValue(c,v); _G.LexusConfig.KillMessage = (val==true or val==1) return true end },
            { Key = "ModMenu_KillCountUI", UI = AliasMap.Switcher, Text = T("Счётчик убийств оружием", "Счётчик убийств оружием"), GetFunc = function() return _G.LexusConfig.KillCountUI end, SetFunc = function(c,v) local val=ESPSelectedValue(c,v); _G.LexusConfig.KillCountUI = (val==true or val==1) return true end },
            { Key = "ModMenu_CollectionHallUnlock", UI = AliasMap.Switcher, Text = T("Открыть Зал Коллекций и витрины", "Открыть Зал Коллекций и витрины"),
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc = function() return _G.LexusConfig.CollectionHallUnlock == true end,
                SetFunc = function(c,v)
                    local val = ESPSelectedValue(c,v)
                    local on = (val == true or val == 1)
                    _G.LexusConfig.CollectionHallUnlock = on
                    if on and type(_G.Aye641InstallCollectionHall) == "function" then pcall(_G.Aye641InstallCollectionHall) end
                    if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                    return true
                end },
            { Key = "ModMenu_SpecialGarageEdit", UI = AliasMap.Switcher, Text = T("Редактор спец-гаража", "Редактор спец-гаража"),
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc = function() return _G.LexusConfig.SpecialGarageEdit == true end,
                SetFunc = function(c,v)
                    local val = ESPSelectedValue(c,v)
                    local on = (val == true or val == 1)
                    _G.LexusConfig.SpecialGarageEdit = on
                    if on and type(_G.Aye641InstallSpecialGarage) == "function" then pcall(_G.Aye641InstallSpecialGarage) end
                    if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                    return true
                end },
            { Key = "ModMenu_HideBackpack", UI = AliasMap.Switcher, Text = T("Скрыть рюкзак (1-6 ур.)", "Скрыть рюкзак (1-6 ур.)"),
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc = function() return _G.LexusConfig.HideBackpack == true end,
                SetFunc = function(c,v)
                    local val = ESPSelectedValue(c,v)
                    _G.LexusConfig.HideBackpack = (val == true or val == 1)
                    if type(_G.Aye641GearHideTick) == "function" then pcall(_G.Aye641GearHideTick) end
                    if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                    return true
                end },
            { Key = "ModMenu_HideArmor", UI = AliasMap.Switcher, Text = T("Скрыть бронежилет (1-6 ур.)", "Скрыть бронежилет (1-6 ур.)"),
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc = function() return _G.LexusConfig.HideArmor == true end,
                SetFunc = function(c,v)
                    local val = ESPSelectedValue(c,v)
                    _G.LexusConfig.HideArmor = (val == true or val == 1)
                    if type(_G.Aye641GearHideTick) == "function" then pcall(_G.Aye641GearHideTick) end
                    if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                    return true
                end },
            { Key = "ModMenu_HideHelmet", UI = AliasMap.Switcher, Text = T("Скрыть шлем (1-6 ур.)", "Скрыть шлем (1-6 ур.)"),
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc = function() return _G.LexusConfig.HideHelmet == true end,
                SetFunc = function(c,v)
                    local val = ESPSelectedValue(c,v)
                    _G.LexusConfig.HideHelmet = (val == true or val == 1)
                    if type(_G.Aye641GearHideTick) == "function" then pcall(_G.Aye641GearHideTick) end
                    if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                    return true
                end },
            { Key = "ModMenu_SkinOpenLink", UI = AliasMap.Switcher, Text = T("Инструкция по скинам (Telegram)", "Инструкция по скинам (Telegram)"), GetFunc = function() return _G.LexusConfig.SkinOpenLink end, SetFunc = function(c,v) _G.LexusConfig.SkinOpenLink = v; if v == true then pcall(function() local Web = require("client.slua.logic.url.logic_webview_sdk"); if Web and Web.OpenURL then Web:OpenURL("https://t.me/aye641") end end) end return true end },
        }

        local StackFeedback = {
            {Key="Aye641MatchFeedbackConsent",UI=AliasMap.Switcher,
                Text="Отправлять скриншоты результатов @aye641 (до перезапуска)",
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc=function()return _G.Aye641FeedbackV4 and _G.Aye641FeedbackV4.Enabled==true or false end,
                SetFunc=function(c,v)local f=_G.Aye641FeedbackV4;if v==nil then v=c end;return f and f.SetEnabled(v)or false end},
            {Key="Aye641SendScreenshotNow",UI=AliasMap.Switcher,
                Text="Отправить текущий игровой скриншот @aye641",
                GetFunc=function()return false end,
                SetFunc=function(c,v)if v==nil then v=c end;if v==true or v==1 then local f=_G.Aye641FeedbackV4;if f then return f.Manual()end end;return true end},
        }
        local StackPremiumAim = {
            {Key="LunarAim",UI=AliasMap.TitleSwitcher,Text="Аим V1",ExpandIndex=0,
                EventType=-14050701,EventID=1,
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.AimEnabled end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetAim(v) end},
            {Key="LunarAimSpeed",UI=AliasMap.Slider,Text="Скорость наведения (1-200)",ExpandHandle="LunarAim",
                MinValue=1,MaxValue=200,Min=1,Max=200,min=1,max=200,
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.AimSpeed or 100 end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetAimSpeed(v) end},
            {Key="LunarAimTarget",UI=AliasMap.Switcher,Text="Точка наведения",ExpandHandle="LunarAim",
                SwitcherText={"Голова","Тело","Ноги"},SwitcherValue={1,2,3},
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.AimTarget or 1 end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetAimTarget(v) end},
            {Key="LunarAimCircle",UI=AliasMap.Slider,Text="Круг наведения / пули (120-240)",ExpandHandle="LunarAim",
                MinValue=120,MaxValue=240,Min=120,Max=240,min=120,max=240,
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.AimCircle or 120 end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetAimCircle(v) end},
            {Key="LunarAimFOVVisible",UI=AliasMap.Switcher,Text="Круг автонаведения",ExpandHandle="LunarAim",
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.AimFOVVisible end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetAimFOVVisible(v) end},
            {Key="LunarMagic",UI=AliasMap.Switcher,Text="ВОЛШЕБНАЯ ПУЛЯ",ExpandIndex=0,
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.MagicEnabled end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetMagic(v) end},
            {Key="LunarMagicScale",UI=AliasMap.Slider,Text="Сила волшебной пули (%)",
                Min=50,Max=200,MinValue=50,MaxValue=200,min=50,max=200,
                GetFunc=function() return (_G.LunarFeatures and _G.LunarFeatures.Settings and _G.LunarFeatures.Settings.MagicScale) or 100 end,
                SetFunc=function(c,v) if v==nil then v=c end; return _G.LunarFeatures and _G.LunarFeatures.SetMagicScale and _G.LunarFeatures.SetMagicScale(v) or false end},
            {Key="LunarMagicFOVVisible",UI=AliasMap.Switcher,Text="Круг волшебной пули",ExpandHandle="LunarMagic",
                SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
                GetFunc=function() return _G.LunarFeatures and _G.LunarFeatures.Settings.MagicFOVVisible end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetMagicFOVVisible(v) end},
        }

        local function selected(c,v)if v==nil then return c end;return v end
        local function aimV3Row(key,label,min,max,kind)
            local row={Key="Aye641AimV3_"..key,Text=label,UI=kind=="slider"and AliasMap.Slider or AliasMap.Switcher,
                GetFunc=function()local a=_G.Aye641AimV3;return a and a.Settings[key]or(kind=="slider"and min or false)end,
                SetFunc=function(c,v)local a=_G.Aye641AimV3;return a and a.Set(key,selected(c,v))or false end}
            if kind=="slider"then row.Min=min;row.Max=max;row.MinValue=min;row.MaxValue=max;row.min=min;row.max=max
            else row.SwitcherText={"ВКЛ.","ВЫКЛ."};row.SwitcherValue={true,false} end
            return row
        end
        local StackAimV3={
            aimV3Row("AimEnabled","Аим V3"),
            aimV3Row("AimSpeed","Скорость аима",1,200,"slider"),
            aimV3Row("AimFOV","Радиус аима",1,150,"slider"),
            aimV3Row("AimDist","Дальность аима, м",1,500,"slider"),
            aimV3Row("AimTarget","Точка: 1 — голова, 2 — тело, 3 — ноги",1,3,"slider"),
            aimV3Row("AimScopePred","Упреждение",0,3,"slider"),
            aimV3Row("AimVisCheck","Только видимые цели"),
            aimV3Row("AimIgKnock","Пропускать сбитых"),
            aimV3Row("AimIgBot","Пропускать ботов"),
            aimV3Row("AimSniperScope","Снайперский аим в прицеле"),
            aimV3Row("AimShotgun","Аим для дробовиков"),
        }
        -- All four existing aim engines share one native settings category.
        local StackAim={}
        for _,item in ipairs(StackPremiumAim)do StackAim[#StackAim+1]=item end
        local function appendAim(rows)
            local header=rows[1];header.UI=AliasMap.TitleSwitcher;header.ExpandIndex=0
            StackAim[#StackAim+1]=header
            for i=2,#rows do rows[i].ExpandHandle=header.Key;StackAim[#StackAim+1]=rows[i]end
        end
        appendAim(StackAimV3)
        local StackNewFeatures={}
        for _,spec in ipairs({{"Unlock120FPS","Разблокировка 120 FPS"},{"FPSPingHUD","Счётчик FPS на экране"},{"BoostFPS","Оптимизация FPS (Буст)"},{"RemoveFog","Убрать туман"},{"NoSmoke","Нет дыма"},{"NoRadiation","Убрать эффект радиации"},{"PurpleRadiation","Фиолетовый радик"},{"PurpleAtmosphere","Фиолетовая атмосфера"},{"PurpleCrosshair","Фиолетовый неоновый прицел"},{"PurpleVignette","Фиолетовая рамка экрана"},{"BlackSky","Чёрное небо"},{"NoGrass","Нет травы"},{"NoTrees","Нет деревьев/листвы"},{"SmallCrosshair","Маленький прицел / нет разброса"},{"NoRecoil","Нет отдачи"}})do
            local key,label=spec[1],spec[2]
            StackNewFeatures[#StackNewFeatures+1]={Key="Aye641New_"..key,Text=label,UI=AliasMap.Switcher,
                GetFunc=function()local n=_G.Aye641NewFeatures;return n and n.Settings[key]==true or false end,
                SetFunc=function(c,v)local n=_G.Aye641NewFeatures;return n and n.Set(key,selected(c,v))or false end}
        end
        local StackDanger = {}
        for _,item in ipairs(StackSpeed)do StackDanger[#StackDanger+1]=item end
        for _,item in ipairs(StackNewFeatures)do
            item.SwitcherText={"ВКЛ.","ВЫКЛ."};item.SwitcherValue={true,false}
            if item.Key=="Aye641New_NoRecoil"or item.Key=="Aye641New_SmallCrosshair"then
                StackDanger[#StackDanger+1]=item
            else StackIpad[#StackIpad+1]=item end
        end
        for _,item in ipairs(StackFeedback)do StackIpad[#StackIpad+1]=item end
        StackESP[#StackESP+1]={Key="ModMenu_ESPv2",UI=AliasMap.Switcher,Text="ESP v2 (Фиолетовый 90Hz)",
            GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.ESPv2 == true end,
            SetFunc=function(c,v)
                local on = ESPSelectedValue(c,v)
                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                _G.g_vipserver_ESPOptions.ESPv2 = (on == true or on == 1)
                if type(_G.g_vipserver_VIPShotESPForceRefresh) == "function" then pcall(_G.g_vipserver_VIPShotESPForceRefresh) end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                if type(_G.SaveModSettings) == "function" then pcall(_G.SaveModSettings) end
                return true
            end}
        StackESP[#StackESP+1]={Key="ModMenu_GrenadeWarning",UI=AliasMap.Switcher,Text="Предупреждение о гранатах",
            GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.GrenadeWarning == true end,
            SetFunc=function(c,v)
                local on = v
                if on == nil then on = c end
                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                _G.g_vipserver_ESPOptions.GrenadeWarning = (on == true or on == 1)
                if _G.LunarFeatures then
                    if type(_G.LunarFeatures.MarkDirty)=="function" then pcall(_G.LunarFeatures.MarkDirty, true) end
                    if type(_G.LunarFeatures.Wake)=="function" then pcall(_G.LunarFeatures.Wake) end
                end
                if type(_G.SaveModSettings)=="function" then pcall(_G.SaveModSettings) end
                return true
            end}
        StackESP[#StackESP+1]={Key="ModMenu_LootBox",UI=AliasMap.Switcher,Text="ESP: Ящики (Киллбоксы)",
            SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
            EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
            GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.LootBox == true end,
            SetFunc=function(c,v)
                local on = ESPSelectedValue(c,v)
                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                _G.g_vipserver_ESPOptions.LootBox = (on == true or on == 1)
                if not _G.g_vipserver_ESPOptions.LootBox and g_vipserver_ShotESP and g_vipserver_ShotESP.ResetLootBox then
                    pcall(g_vipserver_ShotESP.ResetLootBox)
                end
                if _G.LunarFeatures then
                    if type(_G.LunarFeatures.MarkDirty)=="function" then pcall(_G.LunarFeatures.MarkDirty, true) end
                    if type(_G.LunarFeatures.Wake)=="function" then pcall(_G.LunarFeatures.Wake) end
                    if type(_G.LunarFeatures.NotifyESPSettings)=="function" then pcall(_G.LunarFeatures.NotifyESPSettings) end
                end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                if type(_G.SaveModSettings)=="function" then pcall(_G.SaveModSettings) end
                return true
            end}
        StackESP[#StackESP+1]={Key="ModMenu_HideBots",UI=AliasMap.Switcher,Text="Скрывать ботов в ESP",
            SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
            EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
            GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.HideBots == true end,
            SetFunc=function(c,v)
                local on = ESPSelectedValue(c,v)
                local val = (on == true or on == 1)
                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                _G.g_vipserver_ESPOptions.HideBots = val
                g_vipserver_ShotESP.LastScanClock = -999
                if _G.LunarFeatures then
                    if _G.LunarFeatures.Wall then
                        _G.LunarFeatures.Wall.LastTick = -999
                        _G.LunarFeatures.Wall.LastCleanup = -999
                    end
                    if type(_G.LunarFeatures.MarkDirty) == "function" then pcall(_G.LunarFeatures.MarkDirty, true) end
                    if type(_G.LunarFeatures.Wake) == "function" then pcall(_G.LunarFeatures.Wake) end
                    if type(_G.LunarFeatures.NotifyESPSettings) == "function" then pcall(_G.LunarFeatures.NotifyESPSettings) end
                end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                if type(_G.SaveModSettings) == "function" then pcall(_G.SaveModSettings) end
                return true
            end}
        StackESP[#StackESP+1]={Key="ModMenu_CounterOpacity",UI=AliasMap.Slider,Text="Прозрачность меню ESP (%)",
            Min=0,Max=100,MinValue=0,MaxValue=100,min=0,max=100,
            GetFunc=function() return (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.CounterOpacity) or 100 end,
            SetFunc=function(c,v)
                local val = tonumber(ESPSelectedValue(c,v)) or 100
                val = math.max(0, math.min(100, math.floor(val + 0.5)))
                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                _G.g_vipserver_ESPOptions.CounterOpacity = val
                if type(_G.SaveModSettings) == "function" then pcall(_G.SaveModSettings) end
                return true
            end}
        StackESP[#StackESP+1]={Key="ModMenu_CounterScale",UI=AliasMap.Slider,Text="Размер меню ESP (%)",
            Min=40,Max=150,MinValue=40,MaxValue=150,min=40,max=150,
            GetFunc=function() return (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.CounterScale) or 100 end,
            SetFunc=function(c,v)
                local val = tonumber(ESPSelectedValue(c,v)) or 100
                val = math.max(40, math.min(150, math.floor(val + 0.5)))
                _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                _G.g_vipserver_ESPOptions.CounterScale = val
                if type(_G.SaveModSettings) == "function" then pcall(_G.SaveModSettings) end
                return true
            end}
        SettingPageDefine.ModMenu = {
            Key = "ModMenu",
            Text = 999000, 
            UIKey = "Setting_Page_Privacy", 
            Category = {
                { Key = "Cat_ESP", Text = 999001, Stack = StackESP },
                { Key = "Cat_IPad", Text = 999003, Stack = StackIpad },
                { Key = "Cat_Skin", Text = 999005, Stack = StackSkin },
                { Key = "Cat_Aye641Aim", Text = 999008, Stack = StackAim },
                { Key = "Cat_Danger", Text = 999010, Stack = StackDanger }
            }
        }
        
        table.insert(SettingCatalog, SettingPageDefine.ModMenu)
    end

    if type(__Aye641BindPage) == "function" and SettingPageDefine.ModMenu then
        pcall(__Aye641BindPage, SettingPageDefine.ModMenu, AliasMap)
    end

    local UIManager = _G.UIManager
    if UIManager and type(__Aye641InstallSettings) == "function" then
        __Aye641InstallSettings(UIManager, function() return SettingPageDefine.ModMenu end)
    elseif UIManager and not UIManager._IsModMenuHooked then
        local old_ShowUI = UIManager.ShowUI
        UIManager.ShowUI = function(config, ...)
            local args = {...}
            if type(__Aye641MatchActive) == 'function' and not __Aye641MatchActive() then
                local catalog = args[1]
                if type(catalog) == 'table' then
                    for i = #catalog, 1, -1 do if type(catalog[i]) == 'table' and catalog[i].Key == 'ModMenu' then table.remove(catalog, i) end end
                end
                return old_ShowUI(config, (table.unpack or unpack)(args, 1, select('#', ...)))
            end
            local n = select('#', ...)
            if config and config.keyName then
                local lowerKeyName = string.lower(config.keyName)
                if string.find(lowerKeyName, "setting_main") and not string.find(lowerKeyName, "custom") then
                    local catalog = args[1]
                    if type(catalog) == "table" and catalog[1] and type(catalog[1]) == "table" and catalog[1].Key then
                        for i = #catalog, 1, -1 do
                            if type(catalog[i]) == "table" and catalog[i].Key == "ModMenu" then table.remove(catalog, i) end
                        end
                        catalog[#catalog + 1] = SettingPageDefine.ModMenu
                    end
                end
            end
            return old_ShowUI(config, (table.unpack or unpack)(args, 1, n))
        end
        UIManager._IsModMenuHooked = true
    end
    _G.ModMenuInitialized = UIManager ~= nil and UIManager._IsModMenuHooked == true
end

local function ShowLexusVIPMenu()
    local licenseRuntime=masterESPLicenseInstance
    if not licenseRuntime or not licenseRuntime:isActive() then return end
    if not licenseRuntime.welcomeShownThisSession then return end
    local welcome=licenseRuntime.welcome
    if welcome and welcome._data and welcome._data.Visible then return end
    if _G.LexusMenuAlreadyShown then return end
    if _G.LexusState.MenuStep ~= 0 then return end

    _G.LexusLang = "EN"
    pcall(function()
        local Msg = require("client.slua.logic.common.logic_common_msg_box")
        if not Msg or not Msg.Show then return end

        local function Step_ScamAlert()
            Msg.Show(1, "ОСТЕРЕГАЙТЕСЬ МОШЕННИКОВ", "Официальный канал: @aye641",
                function()
                    local Web = require("client.slua.logic.url.logic_webview_sdk")
                    if Web and Web.OpenURL then
                        Web:OpenURL("https://t.me/aye641")
                    end
                end,
                function() end, "ПЕРЕЙТИ В КАНАЛ", "ЗАКРЫТЬ")
            _G.LexusState.MenuStep = 99
            _G.LexusMenuAlreadyShown = true
        end

        local function Step_Welcome()
            Msg.Show(1, "@aye641",
                "Привет! Меню находится в настройках игры.\nВключайте меньше функций, чтобы избежать задержек. Играйте осторожно!",
                function()
                    _G.InitModMenuTab()
                    Notify("МЕНЮ ДОБАВЛЕНО!\nОткройте настройки (шестерёнка) → МЕНЮ @aye641, чтобы включить функции.")
                    Step_ScamAlert()
                end,
                function() end, "ОТКРЫТЬ МЕНЮ", "ЗАКРЫТЬ")
        end

        _G.LexusState.MenuStep = 1
        Step_Welcome() -- English by default: no language-selection popup.
    end)
end

-- ========================================== 

-- Optional graphics, marks and wall/chams implementations removed.
-- Old Aim V1 removed (Premium Aim from 2.lua installed below).
-- Optional item/vehicle ESP and old ESP V1 implementations removed.
-- =========================================================
-- Original selected features; online license / bypass unchanged
-- =========================================================
-- Original 1.lua bottom-left red PREMIUM CHEATS HUD label.
local DungCuOverlay = { Widget = nil, Slot = nil }

local function CleanUpPermanentDungCu()
    if DungCuOverlay.Widget and slua.isValid(DungCuOverlay.Widget) then
        pcall(function() DungCuOverlay.Widget:RemoveFromParent() end)
        pcall(function() DungCuOverlay.Widget:ConditionalBeginDestroy() end)
    end
    DungCuOverlay.Widget = nil
    DungCuOverlay.Slot = nil
end
_G.CleanUpPermanentDungCu = CleanUpPermanentDungCu

local DungCuLastPositionTime = -1000
local DungCuLastParent = nil
local function EnsurePermanentDungCu()
    if _G.PlayerMapMarker and not _G.DungCu_Protected_V2 then
        local old_IsOurESPWidget = _G.PlayerMapMarker.IsOurESPWidget
        _G.PlayerMapMarker.IsOurESPWidget = function(w)
            if DungCuOverlay.Widget and w == DungCuOverlay.Widget then return false end
            if _G.FovCircleOverlay and _G.FovCircleOverlay.Container and w == _G.FovCircleOverlay.Container then return false end
            if old_IsOurESPWidget then return old_IsOurESPWidget(w) end
            return false
        end
        _G.DungCu_Protected_V2 = true
    end

    if DungCuOverlay.Widget and slua.isValid(DungCuOverlay.Widget) then
        local now = os.clock()
        if now - DungCuLastPositionTime < 0.5 and now >= DungCuLastPositionTime then return end
        DungCuLastPositionTime = now
        pcall(function() DungCuOverlay.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible) end)
        pcall(function()
            if DungCuOverlay.Slot then
                local ui_util = require("client.common.ui_util")
                local vp = ui_util and ui_util.GetViewportSize()
                if vp then
                    local FVector2D = import("Vector2D") or _G.FVector2D

                    local targetX = 120.0
                    local targetY = vp.Y - 60.0

                    local parentCanvas = DungCuOverlay.Widget:GetParent()
                    if slua.isValid(parentCanvas) then
                        local cg = parentCanvas:GetCachedGeometry()
                        local SBL = import("SlateBlueprintLibrary") or import("/Script/UMG.SlateBlueprintLibrary")
                        if cg and SBL and SBL.AbsoluteToLocal then
                            local centerPt = SBL.AbsoluteToLocal(cg, FVector2D(targetX, targetY))
                            if centerPt then
                                targetX = centerPt.X
                                targetY = centerPt.Y
                            end
                        end
                    end
                    DungCuOverlay.Slot:SetPosition(FVector2D(targetX, targetY))
                end
            end
        end)
        return
    end

    local ParentCanvas = nil
    pcall(function()
        local InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        local MainControlBaseUI = InGameUITools and InGameUITools.GetMainControlBaseUI()
        if MainControlBaseUI and slua.isValid(MainControlBaseUI) then
            ParentCanvas = MainControlBaseUI.CanvasPanel_0
            if not slua.isValid(ParentCanvas) then ParentCanvas = MainControlBaseUI.CanvasPanel_42 end
        end
    end)

    if not ParentCanvas or not slua.isValid(ParentCanvas) then return end

    local txtTitle = nil
    pcall(function() txtTitle = CGame:NewObjectFromPath("/Script/UMG.TextBlock", ParentCanvas) end)
    if txtTitle and slua.isValid(txtTitle) then
        pcall(function()
            txtTitle:SetText("")
            local FLinearColor = import("LinearColor") or _G.FLinearColor
            local FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
            local redLinear = FLinearColor and FLinearColor(1.0, 0.0, 0.0, 1.0) or { R = 255, G = 0, B = 0, A = 255 }
            if FSlateColor then
                txtTitle:SetColorAndOpacity(FSlateColor(redLinear))
            else
                txtTitle:SetColorAndOpacity(redLinear)
            end

            if txtTitle.Font then
                local font = txtTitle.Font
                font.Size = 12
                txtTitle.Font = font
            end

            local FVector2D = import("Vector2D") or _G.FVector2D
            txtTitle:SetRenderScale(FVector2D(1.0, 1.0))
            txtTitle:SetRenderTransformPivot(FVector2D(0.5, 0.5))
            txtTitle:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        end)

        local txtSlot = ParentCanvas:AddChildToCanvas(txtTitle)
        if txtSlot then
            pcall(function()
                txtSlot:SetAutoSize(true)
                local FVector2D = import("Vector2D") or _G.FVector2D

                txtSlot:SetAlignment(FVector2D(0.0, 1.0))
                txtSlot:SetZOrder(9999)
            end)
            DungCuOverlay.Slot = txtSlot
        end
        DungCuOverlay.Widget = txtTitle
    end
end

-- ========================================================================
-- LUCKY EGG ESP (item IDs 2230001..2230004)
-- Isolated overlay module: never changes existing ESP, Skins or license logic.
-- Deliberately no polling on startup: activated only by the EGG ESP switch.
-- ========================================================================
local LUCKY_EGG_IDS = {
    [2230001] = {name="Lv.1 Lucky Egg", color={R=150,G=255,B=150,A=255}},
    [2230002] = {name="Lv.2 Lucky Egg", color={R=100,G=200,B=255,A=255}},
    [2230003] = {name="Lv.3 Lucky Egg", color={R=200,G=150,B=255,A=255}},
    [2230004] = {name="Lv.4 Lucky Egg", color={R=255,G=215,B=50,A=255}},
}
_G.LUCKY_EGG_ESP_ON = _G.LUCKY_EGG_ESP_ON == true
_G.LUCKY_EGG_COUNT = _G.LUCKY_EGG_COUNT or {total=0, picked=0}
local eggTimerOwner = nil
local eggScanWorld = nil
local eggActorsCache = {}
local eggLastScan = -1e12
local eggClasses = nil
local eggClassRetryAt = -1e12
local eggNextStartAttempt = 0

-- Preserve the supplied pickup path only when an existing external
-- LUCKY_EGG_PICKUP setting explicitly enables it; EGG ESP alone is visual.
local function LuckyEggPickupOn()
    if type(_G.AK_GetVal) ~= "function" then return false end
    local ok,value=pcall(_G.AK_GetVal,"LUCKY_EGG_PICKUP")
    return ok and (value == true or value == 1)
end

local function GetPickupItemID(pickup)
    if not (slua and slua.isValid and slua.isValid(pickup)) then return nil end
    local id
    pcall(function() id=pickup.ItemID end)
    if not id then pcall(function() id=pickup.ItemId end) end
    if not id then pcall(function() id=pickup:GetItemID() end) end
    if not id then pcall(function() id=pickup.PickupItemID end) end
    if not id then pcall(function() id=pickup:GetPickupItemID() end) end
    if not id then pcall(function()
        local data=pickup.PickUpData
        if data then id=data.ItemID or data.ItemId end
    end) end
    return tonumber(id)
end

local _cachedEggGS = nil
local function _aye_get_num(arr) return arr:Num() end
local function _aye_get_item(arr, idx) return arr:Get(idx) end
local function CollectLuckyEggActors(world, now)
    local result, seen = {}, {}
    if not world then return result end
    local GS = _cachedEggGS
    if not GS then
        local okGS, mod = pcall(import, "GameplayStatics")
        if okGS and mod then
            GS = mod
            _cachedEggGS = mod
        end
    end
    if not (GS and GS.GetAllActorsOfClass) then return result end

    -- Resolve compatible classes once rather than import every class every tick.
    -- Retry infrequently if the game has not loaded these classes yet.
    if not eggClasses or (#eggClasses==0 and now>=eggClassRetryAt) then
        eggClasses={}
        for _,name in ipairs({
            "PickUpWrapperActor", "PickupWrapperActor", "BP_PickUpWrapperActor_C",
            "PickUpWrapperActor_C", "PickupActor", "PickupBaseActor",
        }) do
            local ok, cls=pcall(import,name)
            if ok and cls then eggClasses[#eggClasses+1]=cls end
        end
        eggClassRetryAt=now+8.0
    end
    for _,cls in ipairs(eggClasses) do
        local actors={}
        local ok=pcall(function() GS.GetAllActorsOfClass(world,cls,actors) end)
        if ok and actors then
            -- Both Lua tables and UE TArray-style wrappers may be returned.
            local hasNum = type(actors.Num)=="function"
            local hasGet = type(actors.Get)=="function"
            local count = 0
            if hasNum then
                local okN, c = pcall(_aye_get_num, actors)
                if okN and type(c) == "number" then count = c end
            else
                count = #actors
            end
            for i=1,math.min(count,3000) do
                local a
                if hasGet then
                    local okA, obj = pcall(_aye_get_item, actors, i-1)
                    if okA then a = obj end
                else
                    a = actors[i]
                end
                if a and not seen[a] then
                    seen[a]=true
                    local id=GetPickupItemID(a)
                    if id and LUCKY_EGG_IDS[id] then
                        result[#result+1]={actor=a,id=id}
                    end
                end
            end
        end
    end
    return result
end

function _G.LuckyEggLoop()
    if _G._MOD_EXPIRED or _G.LicenseValid~=true then return end
    local espOn=_G.LUCKY_EGG_ESP_ON == true
    local pickOn=LuckyEggPickupOn()
    if not espOn and not pickOn then return end
    local player=GameplayData and GameplayData.GetPlayerCharacter()
    if not (slua and slua.isValid and slua.isValid(player)) then return end
    local pc=slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
    if not (pc and slua.isValid(pc)) then return end
    local hud
    pcall(function() hud=pc:GetHUD() end)
    if not (hud and slua.isValid(hud)) then return end
    local myPos
    pcall(function() myPos=player:K2_GetActorLocation() end)
    if not myPos then return end
    local now=os.clock()
    local world
    pcall(function() world=slua.getWorld() end)
    if not world then return end
    -- Heavy actor discovery runs at most once every three seconds, not every
    -- frame or every 0.5s as in the supplied snippet; text updates every 1s.
    if world~=eggScanWorld or now<eggLastScan or now-eggLastScan>=3.0 then
        eggScanWorld=world
        eggLastScan=now
        eggActorsCache=CollectLuckyEggActors(world,now)
    end
    _G.LUCKY_EGG_COUNT.total=#eggActorsCache
    for _,entry in ipairs(eggActorsCache) do
        local egg=entry.actor
        if slua.isValid(egg) then
            local pos
            pcall(function() pos=egg:K2_GetActorLocation() end)
            if pos then
                local dx,dy,dz=pos.X-myPos.X,pos.Y-myPos.Y,pos.Z-myPos.Z
                local distM=math.sqrt(dx*dx+dy*dy+dz*dz)/100.0
                local info=LUCKY_EGG_IDS[entry.id]
                if espOn then
                    -- HUD calls are guarded because their signatures vary by build.
                    pcall(function()
                        hud:AddDebugText(string.format("%s  [%dm]",info.name,math.floor(distM)),
                            egg,1.3,{X=0,Y=0,Z=30},{X=0,Y=0,Z=30},
                            info.color,true,false,true,nil,1.0,true)
                    end)
                end
                if pickOn and distM<=8.0 then
                    local success=pcall(function()
                        if egg.OnPickup then egg:OnPickup(player,0)
                        elseif egg.PickupItem then egg:PickupItem(player)
                        elseif egg.OnInteract then egg:OnInteract(player) end
                    end)
                    if success then
                        _G.LUCKY_EGG_COUNT.picked=(_G.LUCKY_EGG_COUNT.picked or 0)+1
                    end
                end
            end
        end
    end
end

function _G.StartLuckyEgg()
    if (not _G.LUCKY_EGG_ESP_ON and not LuckyEggPickupOn()) or _G.LicenseValid~=true then return false end
    if _G.LUCKY_EGG_TIMER then return true end -- never register duplicates
    local pc=slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
    if not (pc and slua and slua.isValid and slua.isValid(pc) and pc.AddGameTimer) then return false end
    local ok,handle=pcall(function()
        return pc:AddGameTimer(1.0,true,function() pcall(_G.LuckyEggLoop) end)
    end)
    if ok then
        -- Some native builds return nil for a successful repeating timer;
        -- a true sentinel prevents creating an unbounded number of timers.
        _G.LUCKY_EGG_TIMER=handle or true
        eggTimerOwner=pc
        return true
    end
    return false
end

function _G.StopLuckyEgg()
    local handle=_G.LUCKY_EGG_TIMER
    if not handle then return end
    local removed=false
    if handle~=true and eggTimerOwner then
        removed=pcall(function() eggTimerOwner:RemoveGameTimer(handle) end)
    end
    if not removed and handle~=true and _G.Game then
        removed=pcall(function() _G.Game:RemoveGameTimer(handle) end)
    end
    -- A timer without a native removal API stays idle while the switch is OFF;
    -- retain its sentinel so re-enabling never creates duplicate timers.
    _G.LUCKY_EGG_TIMER=(removed and nil or true)
    if removed then eggTimerOwner=nil end
    eggActorsCache={}
    _G.LUCKY_EGG_COUNT.total=0
end

-- Premium Cheats watermark follows only the existing ESP toggles.
-- Aim, Speed, Wall, iPad, Skins and other settings do not trigger it.
local premiumLogoESPKeys={"Name","Line","Box","Health","Distance","Skeleton","Counter"}
_G.SyncPremiumESPLogo = function()
    local active=false
    local esp=_G.g_vipserver_ESPOptions
    if type(esp)=="table" then
        for _,key in ipairs(premiumLogoESPKeys) do
            if esp[key]==true then active=true;break end
        end
    end
    if active then EnsurePermanentDungCu()
    elseif DungCuOverlay.Widget then CleanUpPermanentDungCu() end
end

-- Performance guard: avoid recreating installed UI helpers on every 16 ms tick.
-- Only local scheduling flags; game feature state and online verification remain unchanged.
local proIpadSetupComplete = false
local originalHWIDHelperInstalled = false
local lastESPLogoPollClock = -1e9
-- The original required module is stable once available. Keep retry behavior
-- when absent, but skip repeated protected require calls on every frame.
local cachedMainGameplayData = nil
local function MainLoop()
    if isExpired then return end
    if _G.LicenseValid ~= true then return end
    -- One low-frequency retry only if Egg ESP was enabled before the HUD existed.
    if _G.LUCKY_EGG_ESP_ON and not _G.LUCKY_EGG_TIMER then
        local eggNow=os.clock()
        if eggNow>=eggNextStartAttempt then
            eggNextStartAttempt=eggNow+5.0
            pcall(_G.StartLuckyEgg)
        end
    end
    -- Register settings immediately after a verified login; retry only until
    -- the game's native SettingCatalog and UIManager are available.
    if not _G.ModMenuInitialized and type(_G.InitModMenuTab)=="function" then
        pcall(_G.InitModMenuTab)
    end

    -- Merged Lakich periodic re-patch (6s interval; skipped while firing to prevent combat stutters)
    local bpWatchNow = os.clock()
    if type(_G.__AYE641_LAKICH_WATCH_PASS) == "function" and (not _G.__LastLakichWatchAt or bpWatchNow - _G.__LastLakichWatchAt >= 6.0) then
        local gd = cachedMainGameplayData
        local lp = gd and gd.GetPlayerCharacter and gd.GetPlayerCharacter() or nil
        local firingNow = lp and (lp.bIsWeaponFiring == true or (lp.WeaponManagerComponent and lp.WeaponManagerComponent.bIsWeaponFiring == true))
        if not firingNow then
            _G.__LastLakichWatchAt = bpWatchNow
            pcall(_G.__AYE641_LAKICH_WATCH_PASS)
        end
    end

    -- Aim V1/V2 are driven by the shared LunarFeatures runner below.

    -- =====================================================================
    -- HỆ THỐNG LẤY HWID GỐC & ĐỔI HWID ẢO (SPOOFER) CHỐNG BAN
    -- =====================================================================
    if not _G.FakeHWID_Hooked then
    pcall(function()
        local SystemLib = import("KismetSystemLibrary")
        if SystemLib and not _G.FakeHWID_Hooked then
            -- Lưu lại hàm lấy HWID gốc
            _G.Original_GetDeviceId = SystemLib.GetDeviceId

            -- Ghi đè hàm của game
            SystemLib.GetDeviceId = function(...)
                if _G.LexusConfig.FakeHWID then
                    if not _G.FakeHWID_String then
                        _G.FakeHWID_String = _G.__AYE641_FAKE_HWID
                        if not _G.FakeHWID_String then
                            local chars = "0123456789ABCDEF"
                            local hwid = {}
                            for i = 1, 32 do
                                local idx = math.random(1, 16)
                                hwid[i] = chars:sub(idx, idx)
                            end
                            _G.FakeHWID_String = table.concat(hwid)
                        end
                    end
                    return _G.FakeHWID_String
                end
                
                -- Nếu tắt Fake HWID thì trả về HWID thật
                if _G.Original_GetDeviceId then return _G.Original_GetDeviceId(...) end
                return "UNKNOWN"
            end
            _G.FakeHWID_Hooked = true
        end
    end)
    end

    -- Hàm độc lập để bạn lấy HWID Gốc (nếu sau này cần hiển thị)
    -- Keep the exact helper function, but do not reallocate it every tick.
    if not originalHWIDHelperInstalled then
    _G.GetOriginalHWID = function()
        if _G.Original_GetDeviceId then
            return tostring(_G.Original_GetDeviceId())
        end
        local SystemLib = import("KismetSystemLibrary")
        if SystemLib and type(SystemLib.GetDeviceId) == "function" then
            return tostring(SystemLib.GetDeviceId())
        end
        return "UNKNOWN_DEVICE"
    end
    originalHWIDHelperInstalled = true
    end

    if _G.LexusState.CustomTextData == nil then
        _G.LexusState.CustomTextData = {IpadViewFOV=120,IpadViewVehicleFOV=120,IpadViewScopeFOV=60}
    end
    local GameplayData = cachedMainGameplayData
    if not GameplayData then
        local okData, loaded = pcall(require, "GameLua.GameCore.Data.GameplayData")
        if not okData or not loaded then return end
        cachedMainGameplayData = loaded
        GameplayData = loaded
    end
    local pc = GameplayData.GetPlayerController()
    local localPlayer = nil
    if Valid(pc) then localPlayer = pc:GetPlayerCharacterSafety() end
    if not Valid(localPlayer) then
        CleanUpPermanentDungCu()
        return
    end

    -- Same red bottom-left label, visible whenever any enabled menu feature is active.
    local logoPollClock = os.clock()
    if logoPollClock < lastESPLogoPollClock or logoPollClock - lastESPLogoPollClock >= 0.20 then
        lastESPLogoPollClock = logoPollClock
        if type(_G.SyncPremiumESPLogo) == "function" then _G.SyncPremiumESPLogo() end
    end
    -- The welcome UI is one-shot; don't re-evaluate runtime readiness after it.
    if not _G.LexusMenuAlreadyShown and _G.LexusState.MenuStep == 0 then
        ShowLexusVIPMenu()
    end

    -- Original 1.lua Fast Car / Flying Car vehicle acceleration implementation.
    if _G.LexusConfig.FastCar then
        pcall(function()
            local currentVehicle = localPlayer.CurrentVehicle or (type(localPlayer.GetVehicle) == "function" and localPlayer:GetVehicle())
            if Valid(currentVehicle) then
                local rootComp = currentVehicle.RootComponent or (type(currentVehicle.K2_GetRootComponent) == "function" and currentVehicle:K2_GetRootComponent())

                if Valid(rootComp) and type(rootComp.SetAllPhysicsLinearVelocity) == "function" then
                    local isAccelerating = false
                    local moveComp = currentVehicle.VehicleMovement or currentVehicle.MovementComponent
                    if Valid(moveComp) then
                        local throttle = moveComp.ThrottleInput or 0
                        if type(moveComp.GetThrottleInput) == "function" then throttle = moveComp:GetThrottleInput() end
                        if throttle > 0.05 or throttle < -0.05 then isAccelerating = true end
                    end
                    if currentVehicle.bIsPressingGas or (currentVehicle.Throttle and currentVehicle.Throttle ~= 0) then isAccelerating = true end

                    local currentVel = nil
                    if type(currentVehicle.GetVelocity) == "function" then
                        currentVel = currentVehicle:GetVelocity()
                    elseif type(rootComp.GetPhysicsLinearVelocity) == "function" then
                        currentVel = rootComp:GetPhysicsLinearVelocity()
                    elseif rootComp.ComponentVelocity then
                        currentVel = rootComp.ComponentVelocity
                    end

                    if currentVel then
                        local currentSpeed = math.sqrt(currentVel.X ^ 2 + currentVel.Y ^ 2)
                        local minSpeedToBoost = 50.0

                        local maxSpeed = _G.LexusState.CustomTextData.FastCarSpeed or 1850.0

                        local accelFactor = 1.5

                        local brakeFactor = 0.85

                        if currentSpeed > minSpeedToBoost then
                            local dirX = currentVel.X / currentSpeed
                            local dirY = currentVel.Y / currentSpeed

                            if isAccelerating then
                                local targetSpeed = currentSpeed * accelFactor
                                if targetSpeed > maxSpeed then targetSpeed = maxSpeed end
                                local newX = dirX * targetSpeed
                                local newY = dirY * targetSpeed
                                local newZ = currentVel.Z
                                rootComp:SetAllPhysicsLinearVelocity(FVector(newX, newY, newZ), false)
                            else
                                local targetSpeed = currentSpeed * brakeFactor
                                if targetSpeed > minSpeedToBoost then
                                    local newX = dirX * targetSpeed
                                    local newY = dirY * targetSpeed
                                    local newZ = currentVel.Z
                                    rootComp:SetAllPhysicsLinearVelocity(FVector(newX, newY, newZ), false)
                                end
                            end
                        end
                    end
                end
            end
        end)
    end


-- -- ============================================================================
-- PRO IPAD VIEW (FOV + Standard Scaling) - Lobby & Match
-- ============================================================================
-- Set up FOV function and its 0.2 s timer only once after login.
if not proIpadSetupComplete then
_G.ProIpadView = _G.ProIpadView or {
    Active = false,
    LastApply = 0,
}

local function GetPC_Pro()
    local pc = nil
    pcall(function()
        local GD = _G.GameplayData or require("GameLua.GameCore.Data.GameplayData")
        if GD and GD.GetPlayerController then pc = GD.GetPlayerController() end
    end)
    if not slua.isValid(pc) and slua_GameFrontendHUD then
        pcall(function() pc = slua_GameFrontendHUD:GetPlayerController() end)
    end
    return slua.isValid(pc) and pc or nil
end

function _G.ApplyProIpadView()
    if _G.LicenseValid ~= true then return end

    local pc = GetPC_Pro()
    if not slua.isValid(pc) then return end

    local cfg = _G.LexusConfig
    if not cfg then return end

    local char = nil
    pcall(function() char = pc:GetPlayerCharacterSafety() end)

    local inVehicle = false
    local isAiming = false
    if slua.isValid(char) then
        pcall(function() inVehicle = slua.isValid(char.CurrentVehicle) end)
        pcall(function() isAiming = (char.bIsWeaponAiming == true) or (char.bIsGunADS == true) end)
    end

    local targetFOV = 0 -- 0 means default game FOV
    local tpp = char and char.ThirdPersonCameraComponent

    if isAiming and cfg.IpadViewScope then
        targetFOV = (_G.LexusState.CustomTextData and _G.LexusState.CustomTextData.IpadViewScopeFOV) or 60
    elseif inVehicle and cfg.IpadViewVehicle then
        targetFOV = (_G.LexusState.CustomTextData and _G.LexusState.CustomTextData.IpadViewVehicleFOV) or 120
    elseif not inVehicle and cfg.IpadView then
        targetFOV = (_G.LexusState.CustomTextData and _G.LexusState.CustomTextData.IpadViewFOV) or 120
    end

    local now = os.clock()
    local stateChanged = (targetFOV ~= _G.ProIpadView.LastTargetFOV)
        or (isAiming ~= _G.ProIpadView.LastAiming)
        or (inVehicle ~= _G.ProIpadView.LastVehicle)
        or (pc ~= _G.ProIpadView.LastPC)
        or (char ~= _G.ProIpadView.LastChar)

    if not stateChanged and _G.ProIpadView.LastApply and now >= _G.ProIpadView.LastApply and (now - _G.ProIpadView.LastApply) < 0.25 then
        return
    end

    _G.ProIpadView.LastApply = now
    _G.ProIpadView.LastTargetFOV = targetFOV
    _G.ProIpadView.LastAiming = isAiming
    _G.ProIpadView.LastVehicle = inVehicle
    _G.ProIpadView.LastPC = pc
    _G.ProIpadView.LastChar = char

    -- Apply FOV immediately on ADS / state change
    if targetFOV > 0 then
        pcall(function()
            if pc.FOV then pc:FOV(targetFOV) end
            if slua.isValid(tpp) then tpp.FieldOfView = targetFOV end
            local vehCam = char and char.VehicleCameraComponent
            if slua.isValid(vehCam) then vehCam.FieldOfView = targetFOV end
        end)
        _G.ProIpadView.Active = true
    else
        if _G.ProIpadView.Active then
            pcall(function()
                if pc.FOV then pc:FOV(0) end
                if slua.isValid(tpp) then tpp.FieldOfView = 90 end
                local vehCam = char and char.VehicleCameraComponent
                if slua.isValid(vehCam) then vehCam.FieldOfView = 90 end
            end)
            _G.ProIpadView.Active = false
        end
    end
end

_G.ProIpadViewLoopStarted = true
proIpadSetupComplete = true
end
    -- [THÊM MỚI] LOGIC GLOW SÚNG (ĐỘC LẬP & SIÊU MƯỢT 0.5s/Lần - ĐẢM BẢO 0% DROP FPS)

    
    -- ========================================================
    -- THỰC THI MOD SKIN ĐƯỢC TÍCH HỢP TRỰC TIẾP VÀO MAIN LOOP (TỐI ƯU TUYỆT ĐỐI)
    -- ========================================================
    -- ========================================================
    -- THỰC THI MOD SKIN HÒM XÁC / PET / KILL MESSAGE / ÉP V7.5 CHẠY
    -- ========================================================
    pcall(_G.ApplyProIpadView)
    if _G.LexusConfig.ModSkin then
        local curTime = os.clock()
        if _G._LastSkinPlayer ~= localPlayer then
            _G._LastSkinPlayer = localPlayer
            _G.LastSkinUpdateTime = nil
        end
        -- Tăng thời gian check từ 1.0s lên 2.5s để chống Spam giật lag khi Bật/Tắt công tắc
        if not _G.LastSkinUpdateTime or curTime < _G.LastSkinUpdateTime or (curTime - _G.LastSkinUpdateTime) > 2.5 then
            _G.LastSkinUpdateTime = curTime
            pcall(function()
                local isAlive = type(localPlayer.IsAlive) == "function" and localPlayer:IsAlive() or true
                if isAlive then
                    if _G.HandlePetLogic then _G.HandlePetLogic() end
                    
                    if _G.LexusConfig.SkinDeadBox and _G.DeadBox_TemperRequest and _G.NeedCheckDeadBoxTimer > 0 then
                        _G.DeadBox_TemperRequest(pc)
                    end

                    if _G.AddOutfit then
                        -- [PHÂN LUỒNG NGỦ ĐÔNG RÕ RÀNG]
                        if _G.AddOutfit.isInRealMatch() then
                            -- LUỒNG 1: TRONG TRẬN (SẢNH NGỦ ĐÔNG)
                            _G.AddOutfitLobbyRestored = false 
                            
                            -- [FIX FPS] CHIA NHỎ TIẾN TRÌNH TẢI SKIN (STAGGERED LOADING)
                            local ticker = require("common.time_ticker")
                            if ticker and ticker.AddTimerOnce then
                                _G.AddOutfit.matchApplyAllSlots(localPlayer)
                                ticker.AddTimerOnce(0.2, function()
                                    if slua.isValid(localPlayer) and _G.AddOutfit.isInRealMatch() then 
                                        _G.AddOutfit.matchApplyHat(localPlayer) 
                                    end
                                end)
                                ticker.AddTimerOnce(0.4, function()
                                    if slua.isValid(localPlayer) and _G.AddOutfit.isInRealMatch() then 
                                        _G.AddOutfit.matchApplyWeaponSkin(localPlayer) 
                                    end
                                end)
                                ticker.AddTimerOnce(0.6, function()
                                    if slua.isValid(localPlayer) and _G.AddOutfit.isInRealMatch() and _G.AddOutfit.isCharacterAirborne(localPlayer) then
                                        _G.AddOutfit.applyAirborneSlots(localPlayer, true)
                                    end
                                end)
                            else
                                _G.AddOutfit.matchApplyAllSlots(localPlayer)
                                _G.AddOutfit.matchApplyHat(localPlayer)
                                _G.AddOutfit.matchApplyWeaponSkin(localPlayer)
                                if _G.AddOutfit.isCharacterAirborne(localPlayer) then
                                    _G.AddOutfit.applyAirborneSlots(localPlayer, true)
                                end
                            end
                        else
                            -- LUỒNG 2: NGOÀI SẢNH LOBBY (TRONG TRẬN NGỦ ĐÔNG)
                            _G.AddOutfit.reapplyLobbyEquipped()
                        end
                    end
                end
            end)
        end
    end

    -- CHẶN HIGGSBOSON THEO THỜI GIAN THỰC LÀM AN TOÀN TUYỆT ĐỐI MÀ KHÔNG GÂY VĂNG GAME
    pcall(function()
        if Valid(pc) then
            if pc.HiggsBoson then pc.HiggsBoson.bMHActive = false; pc.HiggsBoson.bCallPreReplication = false end
            if pc.HiggsBosonComponent then pc.HiggsBosonComponent.bMHActive = false; pc.HiggsBosonComponent.bCallPreReplication = false end
        end
    end)

end

_G.LexusState.LoopToken = (_G.LexusState.LoopToken or 0) + 1 
local myToken = _G.LexusState.LoopToken

local function ExpiredTick()
    if not _G.LexusNotifiedPopup then
        pcall(function()
            local Msg = require("client.slua.logic.common.logic_common_msg_box")
            if Msg and Msg.Show then
                Msg.Show(1, "СРОК ДЕЙСТВИЯ МЕНЮ ИСТЁК", "• Оформление и настройка меню\n• Разработка инструментов Lua\n• Индивидуальные модификации\nКонтакт: @aye641", 
                function() 
                    local Web = require("client.slua.logic.url.logic_webview_sdk")
                    if Web and Web.OpenURL then Web:OpenURL("https://t.me/aye641") end 
                end, 
                function() end, "CLICK OWNER", "ЗАКРЫТЬ")
                _G.LexusNotifiedPopup = true 
            end
        end)
        
        if not _G.LexusNotifiedPopup then
            local okTicker, ticker = pcall(require, "common.time_ticker") 
            if okTicker and ticker and ticker.AddTimerOnce then 
                ticker.AddTimerOnce(2.0, ExpiredTick) 
            end
        end
    end
end
local cachedFastTickTicker = nil



do
 local p={id=nil,candidate=nil,busy=false,due=0,sent=0,status="initializing"}
 local filename="aye641_device_id.txt"
 local function valid(v) return type(v)=="string" and #v==32 and not v:find("[^0-9a-f]") end
 local function clean(v) if type(v)=="string" then v=v:match("^%s*(.-)%s*$") end return valid(v) and v or nil end
 local paths={filename}
 local packages={"com.tencent.ig","com.pubg.imobile","com.pubg.krmobile","com.vng.pubgmobile","com.rekoo.pubgm"}
 for _,package in ipairs(packages) do
  paths[#paths+1]="/storage/emulated/0/Android/data/"..package.."/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/"..filename
 end
 local okHome,home=pcall(function()return os.getenv("HOME")end)
 if okHome and type(home)=="string" then paths[#paths+1]=home.."/Documents/ShadowTrackerExtra/Saved/"..filename end
 local function readID()
  if Client and type(Client.LoadFileToString)=="function" then local ok,v=pcall(Client.LoadFileToString,filename);if ok and clean(v) then return clean(v) end end
  if io and type(io.open)=="function" then
   for _,path in ipairs(paths) do
    local ok,v=pcall(function()local f=io.open(path,"rb");if not f then return nil end local value=f:read("*a");f:close();return clean(value)end)
    if ok and valid(v) then return v end
   end
  end
 end
 local function saveID(id)
  local existing=readID();if existing then return existing end
  if Client and type(Client.SaveStringToFile)=="function" then pcall(Client.SaveStringToFile,id,filename);local found=readID();if found then return found end end
  if io and type(io.open)=="function" then
   for _,path in ipairs(paths) do
    pcall(function()local f=io.open(path,"wb");if f then f:write(id);f:close()end end)
    local found=readID();if found then return found end
   end
  end
 end
 local function now() local ok,n=pcall(os.time);if ok and type(n)=="number" then return n end return os.clock() end
 local credentials="build_id=savecfg-v5&build_key=akMLeQjZMkNHTFfahrzsm66wbvlnx9ngFB8RaNnfje8"
 local function request(path,body,callback)
  local ok=pcall(function()
   local mm=ModuleManager
   if not mm or type(mm.GetModule)~="function" or not mm.CommonModuleConfig then
    local loaded,value=pcall(require,"client.module_framework.ModuleManager")
    if loaded then mm=value end
   end
   if not mm or type(mm.GetModule)~="function" or not mm.CommonModuleConfig then p.status="http_unavailable";return end
   local manager=mm.GetModule(mm.CommonModuleConfig.http_manager)
   if not manager or type(manager.Post)~="function" then p.status="http_unavailable";return end
   p.busy=true;p.sent=now()
   manager:Post("https://aye641-savecfg-v4.dazzlingferret17.chatgpt.site"..path,{["Content-Type"]="application/x-www-form-urlencoded",["User-Agent"]="Mozilla/5.0",["OAI-Sites-Authorization"]="Bearer HObOjVc4h2aKnthne5aYrM_Z3lncIKam42t8cL3ghCg"},credentials..body,nil,function(success,data)
    if _G.Aye641Presence~=p then return end
    p.busy=false
    if success and type(data)=="string" then callback(data) else p.status="network_error" end
   end,10)
  end)
  if not ok then p.busy=false;p.status="request_error" end
 end
 p.id=readID()
 p.step=function()
  if _G.Aye641Presence~=p then return end
  local n=now()
  if p.busy and n-p.sent<12 then return end
  if n<p.due then return end
  p.busy=false;p.due=n+20
  if not p.id then p.id=readID() end
  if not p.id and p.candidate then p.id=saveID(p.candidate);if not p.id then p.status="storage_unavailable";return end end
  if not p.id then
   request("/api/device/register","",function(data)
    local id=data:match('"device_id"%s*:%s*"([0-9a-f]+)"')
    if valid(id) then p.candidate=id;p.id=saveID(id);if p.id then p.due=0;pcall(p.step) else p.status="storage_unavailable" end else p.status="invalid_registration" end
   end)
   return
  end
  request("/api/presence","&device_id="..p.id,function(data)
   if data:find('"recorded"%s*:%s*true') then p.status="online" else p.status="rejected" end
  end)
 end
 _G.Aye641Presence=p
 pcall(p.step)
end

local function FastTick()
    -- Presence disabled (offline/worker mode)
    if isExpired then 
        if not _G.LexusNotifiedExpire then
            Notify("Срок действия мода истёк! Для продления напишите @aye641.")
            _G.LexusNotifiedExpire = true
            ExpiredTick() 
        end
        return 
    end

    -- LICENSE GATE: key verify nahi to loop wait karega, mod dead rahega
    if _G.LicenseValid ~= true then
        if myToken ~= _G.LexusState.LoopToken then return end
        local okT, tkr = pcall(require, "common.time_ticker")
        if okT and tkr and tkr.AddTimerOnce then
            tkr.AddTimerOnce(1.0, FastTick)
        end
        return
    end

    if myToken ~= _G.LexusState.LoopToken then return end
    pcall(MainLoop) 
    local ticker = cachedFastTickTicker
    if not ticker then
        local okTicker, loaded = pcall(require, "common.time_ticker")
        if okTicker and loaded then
            ticker = loaded
            cachedFastTickTicker = loaded
        end
    end
    local tickDelay = (_G.LexusConfig and (_G.LexusConfig.FastCar or _G.LexusConfig.FlyCar)) and 0.016 or 0.08
    local okArm = false
    if ticker and ticker.AddTimerOnce then
        okArm = pcall(ticker.AddTimerOnce, tickDelay, FastTick)
    end
    if not okArm then
        cachedFastTickTicker = nil
        local okR, loaded = pcall(require, "common.time_ticker")
        if okR and loaded and loaded.AddTimerOnce then
            cachedFastTickTicker = loaded
            pcall(loaded.AddTimerOnce, tickDelay, FastTick)
        end
    end
end

-- LICENSE: FastTick khud license ka wait karega, isliye hamesha start karo
-- VIP Notify sirf license valid hone par _G.OnLicenseValid me hoga
FastTick()

-- License valid hote hi resumable systems ko kick karo
_G.OnLicenseValid = function()
    if _G.LicenseStarted == true then return end
    _G.LicenseStarted = true
    pcall(function()
        Notify("Лицензия активна — мод запущен!")
    end)
    pcall(function()
        if _G.StartBypass_VIP_v3 then _G.StartBypass_VIP_v3() end
        if _G.LexusConfig and _G.LexusConfig.AutoHead == true then
            if _G.InitializeAutoHeadHooks then _G.InitializeAutoHeadHooks() end
        end
        if _G.InitAllModSystems_G then _G.InitAllModSystems_G() end
    end)
end

-- File load par turant license check (BeginPlay ka wait nahi)
pcall(function()
    local okT2, tkr2 = pcall(require, "common.time_ticker")
    if _G.License_Validate then pcall(_G.License_Validate, function() end) end
end)

-- Old autostart ab FastTick polling se handle hota hai (duplicate loop avoid)

-- ===================================================================================
-- SYSTEM HOOKS TỪ BYPASS MỚI
-- ===================================================================================
local function InitAllModSystems()
    if isExpired then return end 
    if _G.LicenseValid ~= true then return end

    pcall(function()
        if _G.StartBypass_VIP_v3 then _G.StartBypass_VIP_v3() end
        if _G.LexusConfig and _G.LexusConfig.AutoHead == true then
            if _G.InitializeAutoHeadHooks then _G.InitializeAutoHeadHooks() end
        end
    end)

    local GameplayData = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
    if not GameplayData then return end

    pcall(function()
        local LocalPlayer = GameplayData.GetPlayerCharacter and GameplayData.GetPlayerCharacter()
        if slua.isValid(LocalPlayer) then
            if LocalPlayer.bHasShownDevNotice == nil then
                LocalPlayer.bHasShownDevNotice = false 
                LocalPlayer.bHasShownExpiredNotice = false 
                LocalPlayer.bIsDeadFlag = false
            end
        end
    end)
end
_G.InitAllModSystems_G = InitAllModSystems

-- LICENSE: timer retry karega jab tak key valid na ho
pcall(function()
    local function TryInitSystems()
        if isExpired then return end
        if _G.LicenseValid == true then
            pcall(InitAllModSystems)
        else
            require("common.time_ticker").AddTimerOnce(1.0, TryInitSystems)
        end
    end
    pcall(TryInitSystems)
    local menuRetries = 0
    local function EnsureModMenuLoaded()
        if _G.ModMenuInitialized then return end
        if type(_G.InitModMenuTab) == "function" then pcall(_G.InitModMenuTab) end
        if _G.ModMenuInitialized then return end
        menuRetries = menuRetries + 1
        if menuRetries < 24 then
            local okT, ticker = pcall(require, "common.time_ticker")
            if okT and ticker and type(ticker.AddTimerOnce) == "function" then
                ticker.AddTimerOnce(0.5, EnsureModMenuLoaded)
            end
        end
    end
    pcall(EnsureModMenuLoaded)
end)

-- ==============================================================================
-- Inventory skin autoload compatibility: keep all original skin hooks intact.
-- The original config default is OFF, so this starts the existing wardrobe
-- pipeline without requiring a manual switch each new session.
if _G.LexusConfig then _G.LexusConfig.ModSkin = true end

-- ================= BẮT ĐẦU CORE ADD-OUTFIT V7.5 (HỆ THỐNG SKIN) =================
-- ==============================================================================
-- Bảng map ID phụ kiện gốc ra index mảng
_G.BaseAttachToIndex = {
    [201010]=1, [201005]=1, [201004]=1, [201009]=2, [201003]=2, [201002]=2, 
    [201011]=3, [201007]=3, [201006]=3, [204012]=4, [204005]=4, [204008]=4, 
    [204011]=5, [204004]=5, [204007]=5, [204013]=6, [204006]=6, [204009]=6, 
    [203001]=7, [203002]=8, [203003]=9, [203014]=10, [203004]=11, [203015]=12, [203005]=13, 
    [202002]=14, [202001]=15, [202004]=16, [202005]=17, [202007]=18, [202006]=19, 
    [205002]=20, [205003]=20, [205001]=20, [203018]=21, [204014]=22 
}

-- DÁN ID PHỤ KIỆN CỦA BẠN VÀO BÊN TRONG NGOẶC NHỌN DƯỚI ĐÂY ↓↓↓
_G.VIP_Attachments = {
    
    [1101004236]={1010042307,1010042306,1010042308,1010042304,1010042300,1010042305,1010042299,1010042298,1010042297,1010042296,1010042295,1010042294,0,1010042314,1010042309,1010042316,1010042317,1010042318,1010042310,1010042315,1010042319,0},
    [1101001116]={1010011106,1010011107,1010011108,0,1010011109,1010011112,1010011105,1010011104,1010011103,0,1010011102,0,0,0,0,0,0,0,0,0,0,0},
    [1101001128]={1010011232,1010011233,1010011234,1010011228,1010011227,1010011229,1010011226,1010011225,1010011224,1010011223,1010011222,0,0,0,0,0,0,0,0,0,0,0},
    [1101001154]={1010011487,1010011488,1010011489,1010011493,1010011490,1010011494,1010011486,1010011485,1010011484,1010011483,1010011482,1010011497,0,0,0,0,0,0,0,0,1010011498,0},
    [1101001174]={1010011667,1010011668,1010011669,1010011673,1010011670,1010011674,1010011666,1010011665,1010011664,1010011663,1010011662,0,0,0,0,0,0,0,0,0,0,0},
    [1101001213]={1010012067,1010012068,1010012069,1010012072,1010012070,1010012073,1010012066,1010012065,1010012064,1010012063,1010012062,0,0,0,0,0,0,0,0,0,1010012074,0},
    [1101001231]={1010012267,1010012268,1010012269,1010012273,1010012272,1010012274,1010012266,1010012265,1010012264,1010012263,1010012262,1010012075,0,0,0,0,0,0,0,0,1010012275,0},
    [1101001242]={1010012357,1010012358,1010012359,1010012363,1010012362,1010012364,1010012356,1010012355,1010012354,1010012353,1010012352,1010012276,0,0,0,0,0,0,0,0,1010012365,0},
    [1101001249]={1010012437,1010012438,1010012439,1010012443,1010012442,1010012444,1010012436,1010012435,1010012434,1010012433,1010012432,1010012366,0,0,0,0,0,0,0,0,1010012445,0},
    [1101001256]={1010012588,1010012589,1010012590,1010012593,1010012592,1010012594,1010012587,1010012586,1010012585,1010012584,1010012583,1010012582,0,0,0,0,0,0,0,0,1010012595,0},
    [1101001265]={1010012698,1010012699,1010012700,1010012703,1010012702,1010012704,1010012697,1010012696,1010012695,1010012694,1010012693,1010012692,0,0,0,0,0,0,0,0,1010012705,0},
    [1101001276]={1010012698,1010012699,1010012700,1010012703,1010012702,1010012704,1010012697,1010012696,1010012695,1010012694,1010012693,1010012692,0,0,0,0,0,0,0,0,1010012705,0},
    [1101002029]={1010020249,1010020250,1010020255,1010020247,1010020246,1010020248,1010020240,1010020239,1010020238,1010020237,1010020236,1010020235,0,0,0,0,0,0,0,1010020257,1010020256,1010020258},
    [1101002056]={1010020519,0,0,1010020517,1010020516,1010020518,1010020500,1010020509,1010020508,1010020507,1010020506,1010020505,0,0,0,0,0,0,0,0,0,0},
    [1101002081]={1010020768,1010020769,1010020770,1010020766,1010020760,1010020767,1010020759,1010020758,1010020757,1010020756,1010020755,1010020776,0,0,0,0,0,0,0,1010020775,1010020777,1010020778},
    [1101003070]={1010030654,1010030653,1010030655,1010030649,1010030648,1010030650,1010030647,1010030646,1010030645,1010030644,1010030643,1010030642,0,1010030658,1010030656,1010030660,1010030662,1010030659,1010030657,0,1010030663,0},
    [1101003080]={1010030754,1010030753,1010030755,1010030749,1010030748,1010030750,1010030747,1010030746,1010030745,1010030744,1010030743,1010030742,0,1010030758,1010030756,1010030760,1010030762,1010030759,1010030757,0,1010030763,0},
    [1101003099]={1010030943,1010030944,1010030945,1010030939,1010030938,1010030942,1010030937,1010030936,1010030935,1010030934,1010030933,1010030932,0,1010030947,1010030946,1010030948,1010030949,1010030953,1010030952,0,1010030955,0},
    [1101003119]={1010031139,1010031140,1010031142,1010031138,1010031137,1010031146,1010031136,1010031135,1010031134,1010031133,1010031132,0,0,1010031144,1010031143,0,0,0,1010031145,0,0,0},
    [1101003146]={1010031229,1010031230,1010031237,1010031228,1010031227,1010031242,1010031226,1010031225,1010031224,1010031223,1010031222,0,0,1010031239,1010031238,0,0,0,1010031240,0,0,0},
    [1101003167]={1010031609,1010031610,1010031613,1010031608,1010031607,1010031617,1010031606,1010031605,1010031604,1010031603,1010031602,1010031618,0,1010031615,1010031614,1010031620,1010031622,1010031619,1010031616,0,1010031623,0},
    [1101003181]={1010031765,1010031764,1010031766,1010031759,1010031758,1010031763,1010031757,1010031756,1010031755,1010031754,1010031753,1010031752,0,1010031769,1010031767,1010031773,1010031774,1010031772,1010031768,0,1010031775,0},
    [1101003195]={1010031912,1010031911,1010031913,1010031908,1010031907,1010031909,1010031906,1010031905,1010031904,1010031903,1010031902,1010031901,0,1010031916,1010031914,1010031918,1010031919,1010031917,1010031915,0,1010031921,0},
    [1101003208]={1010032034,1010032033,1010032045,1010032029,1010032028,1010032032,1010032027,1010032026,1010032025,1010032024,1010032023,1010032022,0,1010032038,1010032036,1010032042,1010032043,1010032039,1010032037,0,1010032044,0},
    [1101004046]={1010040474,1010040475,1010040476,1010040472,1010040471,1010040473,1010040470,1010040469,1010040468,1010040467,1010040466,1010040481,0,1010040479,1010040477,1010040482,1010040483,1010040484,1010040478,1010040480,1010040485,0},
    [1101004062]={1010040578,1010040577,1010040579,1010040575,1010040570,1010040576,1010040569,1010040568,1010040567,1010040566,1010040565,1010040564,0,1010040585,1010040580,1010040587,1010040588,1010040589,1010040584,1010040586,1010040590,1010040594},
    [1101004098]={1010040924,1010040926,1010040925,0,1010040937,1010040938,1010040935,1010040934,1010040929,1010040928,1010040927,0,0,1010040939,1010040945,0,0,0,1010040944,1010040936,0,0},
    [1101004138]={1010041136,1010041137,1010041138,1010041134,1010041129,1010041135,1010041128,1010041127,1010041126,1010041125,1010041124,0,0,1010041145,1010041139,0,0,0,1010041144,1010041146,0,0},
    [1101004163]={1010041570,1010041574,1010041575,1010041568,1010041567,1010041569,1010041566,1010041565,1010041564,1010041560,1010041554,0,0,1010041578,1010041576,0,0,0,1010041577,1010041579,0,0},
    [1101004201]={1010041956,1010041957,1010041958,1010041950,1010041949,1010041955,1010041948,1010041947,1010041946,1010041945,1010041944,1010041967,0,1010041965,1010041959,0,0,0,1010041960,1010041966,0,0},
    [1101004209]={1010042038,1010042037,1010042039,1010042035,1010042034,1010042036,1010042029,1010042028,1010042027,1010042026,1010042025,1010042024,0,1010042046,1010042044,1010042048,1010042049,1010042054,1010042045,1010042047,1010042055,0},
    [1101004218]={1010042128,1010042127,1010042129,1010042125,1010042124,1010042126,1010042119,1010042118,1010042117,1010042116,1010042115,1010042114,0,1010042136,1010042134,1010042138,1010042139,1010042144,1010042135,1010042137,1010042145,0},
    [1101004226]={1010042238,1010042237,1010042239,1010042235,1010042234,1010042236,1010042233,1010042232,1010042231,1010042219,1010042218,1010042217,0,1010042243,1010042241,1010042245,1010042246,1010042247,1010042242,1010042244,1010042248,0},
    [1101004246]={1010042406,1010042407,1010042408,1010042404,1010042400,1010042405,1010042399,1010042398,1010042397,1010042396,1010042395,1010042394,0,1010042414,1010042409,1010042416,1010042417,1010042418,1010042410,1010042415,1010042419,1010042420},
    [1101005038]={0,0,1010050327,1010050329,1010050328,1010050330,1010050326,1010050325,1010050324,1010050323,1010050322,1010050334,0,0,0,0,0,0,0,0,0,0},
    [1101005052]={0,0,1010050467,1010050469,1010050468,1010050470,1010050466,1010050465,1010050464,1010050463,1010050462,1010050473,0,0,0,0,0,0,0,0,0,0},
    [1101005098]={0,0,1010050928,1010050930,1010050929,1010050932,1010050927,1010050926,1010050925,1010050924,1010050923,1010050922,0,0,0,0,0,0,0,0,0,0},
    [1101006062]={1010060573,1010060572,1010060574,1010060564,1010060563,1010060571,1010060562,1010060561,1010060554,1010060553,1010060552,1010060551,0,1010060583,1010060581,1010060591,1010060592,1010060584,1010060582,0,1010060593,0},
    [1101006075]={1010060702,1010060701,1010060703,1010060698,1010060697,1010060699,1010060696,1010060695,1010060694,1010060693,1010060692,1010060691,0,1010060706,1010060704,1010060708,1010060709,1010060707,1010060705,0,1010060711,0},
    [1101006085]={1010060796,1010060795,1010060797,1010060793,1010060789,1010060794,1010060788,1010060787,1010060786,1010060785,1010060784,1010060783,0,1010060800,1010060798,1010060804,1010060805,1010060803,1010060799,0,1010060806,0},
    [1101007046]={1010070410,1010070413,1010070414,1010070408,1010070407,1010070409,1010070406,1010070405,1010070404,1010070403,1010070402,1010070418,0,1010070417,1010070415,1010070420,1010070422,1010070419,1010070416,0,1010070423,0},
    [1101007062]={1010070579,1010070578,1010070581,1010070576,1010070575,1010070577,1010070574,1010070573,1010070572,1010070571,1010070569,1010070568,0,1010070584,1010070582,1010070585,1010070586,1010070587,1010070583,0,1010070588,0},
    [1101007071]={1010070663,1010070662,1010070664,1010070659,1010070658,1010070660,1010070657,1010070656,1010070655,1010070654,1010070653,1010070652,0,1010070667,1010070665,1010070668,1010070669,1010070670,1010070666,0,1010070672,0},
    [1101008051]={1010080463,1010080464,1010080465,1010080459,1010080458,1010080462,1010080457,1010080456,1010080455,1010080454,1010080453,1010080452,0,1010080467,1010080466,1010080468,1010080469,1010080473,1010080472,0,1010080475,0},
    [1101008061]={1010080563,1010080564,1010080565,1010080559,1010080558,1010080562,1010080557,1010080556,1010080555,1010080554,1010080553,0,0,1010080567,1010080566,0,0,0,1010080572,0,0,0},
    [1101008070]={1010080609,1010080612,1010080613,1010080608,1010080607,1010080617,1010080606,1010080605,1010080604,1010080603,1010080602,0,0,1010080615,1010080614,0,0,0,1010080616,0,0,0},
    [1101008081]={1010080740,1010080743,1010080745,1010080738,1010080737,1010080739,1010080736,1010080735,1010080734,1010080733,1010080732,1010080748,0,1010080747,1010080746,1010080750,1010080752,1010080749,1010080744,0,1010080753,0},
    [1101008104]={1010080980,1010080982,1010080984,1010080978,1010080977,1010080979,1010080976,1010080975,1010080974,1010080973,1010080972,1010080992,0,1010080986,1010080985,1010080989,1010080987,1010080993,1010080983,0,1010080988,0},
    [1101008116]={1010081110,1010081112,1010081114,1010081108,1010081107,1010081109,1010081106,1010081105,1010081104,1010081103,1010081102,0,0,1010081116,1010081115,0,0,0,1010081113,0,0,0},
    [1101008126]={1010081210,1010081225,1010081226,1010081208,1010081207,1010081209,1010081206,1010081205,1010081204,1010081203,1010081202,1010081218,0,1010081217,1010081216,1010081219,1010081220,1010081222,1010081214,1010081228,1010081227,1010081229},
    [1101008136]={1010081314,1010081315,1010081316,1010081312,1010081308,1010081313,1010081307,1010081306,1010081305,1010081304,1010081303,1010081302,0,1010081318,1010081317,1010081322,1010081323,1010081325,1010081324,0,1010081326,0},
    [1101008146]={1010081401,1010081402,1010081403,1010081398,1010081397,1010081399,1010081396,1010081395,1010081394,1010081393,1010081392,1010081391,0,1010081405,1010081404,1010081406,1010081407,1010081409,1010081408,0,1010081411,0},
    [1101008154]={1010081531,1010081532,1010081533,1010081528,1010081527,1010081529,1010081526,1010081525,1010081524,1010081523,1010081522,1010081521,0,1010081541,1010081534,1010081542,1010081543,1010081545,1010081544,0,1010081546,0},
    [1101008163]={1010081582,1010081583,1010081584,1010081579,1010081578,1010081580,1010081577,1010081576,1010081575,1010081574,1010081573,1010081572,0,1010081586,1010081585,1010081587,1010081588,1010081590,1010081589,0,1010081592,0},
    [1101012033]={1010120284,1010120285,1010120286,1010120280,1010120279,1010120283,1010120278,1010120277,1010120276,1010120275,1010120274,1010120273,0,0,0,0,0,0,0,0,1010120287,0},
    [1101100012]={1011000066,1011000067,1011000068,0,0,0,1011000058,1011000057,1011000056,1011000055,1011000054,1011000053,0,0,0,0,0,0,0,0,1011000073,0},
    [1101102007]={1011010025,1011010024,1011010026,1011010020,1011010019,1011010023,1011010018,1011010017,1011010016,1011010015,1011010014,1011010013,0,0,0,0,0,0,0,0,1011010027,0},
    [1101102017]={1011020027,1011020028,1011020029,1011020025,1011020024,1011020026,1011020019,1011020018,1011020017,1011020016,1011020015,1011020014,0,1011020036,1011020034,1011020038,1011020039,1011020044,1011020035,1011020037,1011020045,1011020047},
    [1101102025]={1011020127,1011020128,1011020129,1011020125,1011020124,1011020126,1011020119,1011020118,1011020117,1011020116,1011020115,1011020114,0,1011020136,1011020134,1011020138,1011020139,1011020144,1011020135,1011020137,1011020145,0},
    [1101102041]={1011020214,1011020215,1011020216,1011020212,1011020211,1011020213,1011020209,1011020208,1011020207,1011020206,1011020205,1011020204,0,1011020219,1011020217,1011020222,1011020223,1011020224,1011020218,1011020221,1011020225,1011020229},
    [1101102049]={1011020356,1011020357,1011020358,1011020354,1011020350,1011020355,1011020349,1011020348,1011020347,1011020346,1011020345,1011020344,0,1011020364,1011020359,1011020366,1011020367,1011020368,1011020360,1011020365,1011020369,1011020370},
    [1101101007]={1011020436,1011020437,1011020438,1011020434,1011020430,1011020435,1011020429,1011020428,1011020427,1011020426,1011020425,1011020424,0,1011020444,1011020439,1011020446,1011020447,1011020448,1011020440,1011020445,1011020449,1011020450},
    [1102001120]={1020011137,1020011138,1020011139,1020011135,1020011134,1020011136,1020011133,1020011132,0,0,0,0,0,0,0,0,0,0,0,1020011142,0,0},
    [1102001130]={1020011247,1020011248,1020011249,1020011245,1020011244,1020011246,1020011243,1020011242,0,0,0,0,0,0,0,0,0,0,0,1020011250,0,0},
    [1102002043]={1020020372,1020020374,1020020373,1020020383,1020020380,1020020384,1020020379,1020020378,1020020377,1020020376,1020020375,1020020388,0,1020020385,1020020387,0,0,0,1020020386,0,0,0},
    [1102002061]={1020020552,1020020554,1020020553,1020020563,1020020562,1020020564,1020020559,1020020558,1020020557,1020020556,1020020555,1020020578,0,1020020565,1020020567,1020020573,1020020574,1020020572,1020020566,0,1020020569,0},
    [1102002136]={1020021314,1020021313,1020021315,1020021309,1020021308,1020021312,1020021307,1020021306,1020021305,1020021304,1020021303,1020021302,0,1020021318,1020021316,1020021323,1020021324,1020021322,1020021317,0,1020021325,0},
    [1102002424]={1020024193,1020024192,1020024194,1020024189,1020024188,1020024190,1020024187,1020024186,1020024185,1020024184,1020024183,1020024182,0,1020024197,1020024195,1020024199,1020024200,1020024198,1020024196,0,1020024202,0},
    [1102003080]={1020030755,1020030756,1020030758,0,1020030749,1020030754,1020030748,1020030747,1020030746,1020030745,1020030744,1020030764,0,1020030760,0,1020030759,1020030757,0,0,1020030765,0,0},
    [1102003100]={1020030956,1020030957,1020030958,1020030954,1020030950,1020030955,1020030949,1020030948,1020030947,1020030946,1020030945,1020030944,0,1020030964,0,1020030960,1020030959,1020030965,0,1020030967,1020030966,1020030968},
    [1102005064]={1020050588,1020050589,1020050590,0,0,0,1020050587,1020050586,1020050585,1020050584,1020050583,1020050582,0,0,0,0,0,0,0,0,1020050592,0},
    [1103001101]={1030010954,1030010955,1030010956,0,0,0,0,0,0,0,1030010953,1030010952,1030010951,0,0,0,0,0,0,1030010957,0,1030010958},
    [1103001146]={1030011344,1030011345,1030011346,0,0,0,0,0,0,0,1030011343,1030011342,1030011341,0,0,0,0,0,0,1030011347,0,1030011348},
    [1103001154]={1030011484,1030011485,1030011486,0,0,0,0,0,0,0,1030011483,1030011482,1030011481,0,0,0,0,0,0,1030011487,0,1030011488},
    [1103001179]={1030011738,1030011739,1030011741,0,0,0,1030011737,1030011736,1030011735,1030011734,1030011733,1030011732,1030011731,0,0,0,0,0,0,1030011742,1030011743,1030011744},
    [1103001191]={1030011858,1030011859,1030011861,0,0,0,1030011857,1030011856,1030011855,1030011854,1030011853,1030011852,1030011851,0,0,0,0,0,0,1030011862,1030011863,1030011864},
    [1103001202]={1030011948,1030011949,1030011950,0,0,0,1030011947,1030011946,1030011945,1030011944,1030011943,1030011942,1030011941,0,0,0,0,0,0,1030011951,1030011952,1030011953},
    [1103002030]={1030020245,1030020246,1030020247,1030020252,1030020249,1030020253,1030020258,1030020257,1030020256,1030020255,1030020244,1030020243,1030020242,0,0,0,0,0,0,1030020248,0,0},
    [1103002059]={1030020544,1030020545,1030020546,1030020542,1030020539,1030020543,1030020538,1030020537,1030020536,1030020535,1030020534,1030020533,1030020532,0,0,0,0,0,0,1030020547,1030020548,0},
    [1103002087]={1030020824,1030020825,1030020826,0,0,0,1030020818,1030020817,1030020816,1030020815,1030020814,1030020813,1030020812,0,0,0,0,0,0,1030020827,1030020828,0},
    [1103002106]={1030021009,1030021010,1030021012,1030021015,1030021014,1030021016,1030021008,1030021007,1030021006,1030021005,1030021004,1030021003,1030021002,0,0,0,0,0,0,1030021013,1030021017,0},
    [1103002113]={1030021079,1030021080,1030021082,1030021085,1030021084,1030021086,1030021078,1030021077,1030021076,1030021075,1030021074,1030021073,1030021072,0,0,0,0,0,0,1030021083,1030021087,0},
    [1103003022]={1030030165,1030030166,1030030167,1030030172,1030030169,1030030173,0,0,0,0,1030030164,1030030163,1030030162,0,0,0,0,0,0,0,0,0},
    [1103003030]={1030030256,1030030257,1030030258,1030030254,1030030253,1030030255,1030030248,1030030247,1030030246,1030030245,1030030244,1030030243,1030030242,0,0,0,0,0,0,1030030259,1030030249,0},
    [1103003042]={1030030374,1030030375,1030030376,1030030372,1030030369,1030030373,0,0,0,0,1030030364,1030030363,1030030362,0,0,0,0,0,0,1030030377,0,0},
    [1103003051]={1030030458,1030030459,1030030460,1030030456,1030030455,1030030457,0,0,0,0,1030030454,1030030453,1030030452,0,0,0,0,0,0,1030030463,0,0},
    [1103003062]={1030030568,1030030569,1030030570,1030030566,1030030565,1030030567,0,0,0,0,1030030564,1030030563,1030030562,0,0,0,0,0,0,1030030572,0,0},
    [1103003079]={1030030744,1030030745,1030030746,1030030742,1030030740,1030030743,1030030738,1030030737,1030030736,1030030735,1030030734,1030030733,1030030732,0,0,0,0,0,0,1030030747,1030030739,0},
    [1103003087]={1030030825,1030030826,1030030827,1030030823,1030030824,1030030824,1030030818,1030030817,1030030816,1030030815,1030030814,1030030813,1030030812,0,0,0,0,0,0,1030030828,1030030819,0},
    [1103004037]={1030040315,1030040316,1030040317,1030040325,1030040324,1030040323,0,0,0,0,1030040314,1030040313,1030040312,1030040327,1030040326,0,0,0,1030040328,1030040329,0,0},
    [1103006030]={1030060245,1030060246,1030060247,0,1030060253,1030060252,0,0,0,0,1030060244,1030060243,1030060242,0,0,0,0,0,0,0,0,0},
    [1103007028]={1030070233,1030070234,1030070235,1030070226,1030070225,1030070227,1030070218,1030070217,1030070216,1030070215,1030070214,1030070213,1030070212,0,0,0,0,0,0,1030070236,1030070219,0},
    [1103012010]={0,0,0,0,0,0,1030120038,1030120037,1030120036,1030120035,1030120034,1030120033,1030120032,0,0,0,0,0,0,0,0,0},
    [1103012019]={0,0,0,0,0,0,1030120138,1030120137,1030120136,1030120135,1030120134,1030120133,1030120132,0,0,0,0,0,0,0,0,0},
    [1103012031]={0,0,0,0,0,0,1030120258,1030120257,1030120256,1030120255,1030120254,1030120253,1030120252,0,0,0,0,0,0,0,0,0},
    [1103012039]={0,0,0,0,0,0,1030120339,1030120338,1030120337,1030120336,1030120335,1030120334,1030120333,0,0,0,0,0,0,0,0,0},
    [1103102007]={1031020026,1031020027,1031020028,1031020024,1031020023,1031020025,1031020019,1031020018,1031020017,1031020016,1031020015,1031020014,1031020013,0,0,0,0,0,0,1031020029,0,0},
    [1105001034]={0,0,0,0,1050010287,1050010289,1050010286,1050010285,1050010284,1050010283,1050010282,0,0,0,0,0,0,0,0,1050010292,0,0},
    [1105001048]={0,0,0,1050010429,1050010428,1050010434,1050010427,1050010426,1050010425,1050010424,1050010423,0,0,0,0,0,0,0,0,1050010435,0,1050010436},
    [1105001069]={0,0,0,1050010639,1050010638,1050010640,1050010637,1050010636,1050010635,1050010634,1050010633,1050010645,0,0,0,0,0,0,0,1050010643,1050010646,1050010644},
    [1105002091]={0,0,0,0,0,0,1050020847,1050020846,1050020845,1050020844,1050020843,1050020842,0,0,0,0,0,0,0,0,0,1050020848},
    [1105010019]={0,0,0,0,0,0,1050100144,1050100143,1050100142,1050100141,1050100139,1050100138,0,0,0,0,0,0,0,0,0,0},
    -- [ AUG Cửu Vĩ Cuồng Nộ - Dạng Cơ Bản (Màu Đỏ) ]
    [1101006098] = {1010060925,1010060926,1010060927,1010060919,0,1010060924,1010060918,1010060917,1010060916,1010060915,1010060914,1010060913,0,1010060930,1010060928,1010060929,1010060935,1010060934,1010060933,0,1010060936,0},

    -- [ AUG Cửu Vĩ Cuồng Nộ - Dạng Tối Thượng (Màu Vàng) ]
    [1101006106] = {1010061004,1010061005,1010061006,1010060999,1010061000,1010061003,1010060998,1010060997,1010060996,1010060995,1010060994,1010060993,0,1010061009,1010061007,1010061008,1010061014,1010061013,1010061010,0,1010061015,0},
}
-- DÁN ID PHỤ KIỆN CỦA BẠN VÀO TRÊN ĐÂY ↑↑↑

local cached_GameplayStatics = nil
local cached_PlayerTombBox = nil
local cached_ActorClass = nil
_G.NeedCheckDeadBoxTimer = 0

_G.DeadBox_TemperRequest = function(PlayerController)
    if not _G.LexusConfig.SkinDeadBox or _G.NeedCheckDeadBoxTimer <= 0 then return end
    
    local curTime = os.clock()
    if _G.LastCheckDeadBoxTime and (curTime - _G.LastCheckDeadBoxTime) < 2.0 then return end
    _G.LastCheckDeadBoxTime = curTime
    _G.NeedCheckDeadBoxTimer = _G.NeedCheckDeadBoxTimer - 1

    local PlayerCharacter = PlayerController:GetPlayerCharacterSafety()
    if not slua.isValid(PlayerCharacter) then return end
    
    if not cached_GameplayStatics then
        cached_GameplayStatics = import("GameplayStatics")
        cached_ActorClass = import("Actor")
        cached_PlayerTombBox = import("PlayerTombBox")
    end
    
    if not _G.CachedActorArray_DB then
        _G.CachedActorArray_DB = slua.Array(UEnums.EPropertyClass.Object, cached_ActorClass)
    end
    
    local UI_Util = require("client.common.ui_util")
    local GameInstance = UI_Util and UI_Util.GetGameInstance()
    if not GameInstance or not cached_GameplayStatics then return end

    -- Tối ưu: Lấy trước ID người chơi và ID súng/xe ở ngoài vòng lặp để tránh tính toán lại
    local myPlayerKey = PlayerController.PlayerKey
    local currentBoxSkinId = 0
    pcall(function()
        local curVeh = PlayerCharacter.CurrentVehicle or (type(PlayerCharacter.GetCurrentVehicle) == "function" and PlayerCharacter:GetCurrentVehicle())
        if slua.isValid(curVeh) and _G.CurrentEquipVehicleID and _G.CurrentEquipVehicleID ~= 0 then
            currentBoxSkinId = tonumber(tostring(_G.CurrentEquipVehicleID) .. "1") or 0
        else
            -- [FIX CHUẨN VIP]: Lấy ID của vũ khí đang cầm trên tay để xuất đúng hòm xác, Bỏ vòng lặp để chống Drop FPS
            local curWeapon = PlayerCharacter.GetCurrentWeapon and PlayerCharacter:GetCurrentWeapon() or PlayerCharacter.CurrentWeapon
            if slua.isValid(curWeapon) then
                local defineIDObj = curWeapon.GetItemDefineID and curWeapon:GetItemDefineID()
                local curWeaponID = (defineIDObj and slua.isValid(defineIDObj)) and defineIDObj.TypeSpecificID or 0
                
                -- Đối chiếu với kho Skin đã lưu để lấy đúng ID Skin hiện tại
                if curWeaponID > 0 and _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[curWeaponID] then
                    local skinID = _G.AddOutfitLastAppliedSkin[curWeaponID]
                    if skinID and skinID > 1000000 then 
                        currentBoxSkinId = skinID 
                    end
                end
            end
        end
    end)

    if currentBoxSkinId == 0 then return end

    local deadBoxes = cached_GameplayStatics.GetAllActorsOfClass(GameInstance, cached_PlayerTombBox, _G.CachedActorArray_DB)
    if not deadBoxes then return end
    
    local count = type(deadBoxes.Num) == "function" and deadBoxes:Num() or #deadBoxes
    for i = 1, count do
        local deadBoxActor = type(deadBoxes.Get) == "function" and deadBoxes:Get(i-1) or deadBoxes[i]
        if slua.isValid(deadBoxActor) and not deadBoxActor.bIsTDSkinApplied then
            local damageCauser = deadBoxActor.DamageCauser
            -- So sánh cực nhanh bằng MyPlayerKey đã cache
            if slua.isValid(damageCauser) and damageCauser.PlayerKey == myPlayerKey then
                local DeadBoxAvatarComponent = deadBoxActor.DeadBoxAvatarComponent_BP
                if slua.isValid(DeadBoxAvatarComponent) then
                    pcall(function()
                        DeadBoxAvatarComponent:ResetItemAvatar()
                        DeadBoxAvatarComponent:PreChangeItemAvatar(currentBoxSkinId)
                        DeadBoxAvatarComponent:SyncChangeItemAvatar(currentBoxSkinId)
                    end)
                    deadBoxActor.bIsTDSkinApplied = true
                end
            end
        end
    end
end

--[[ AddOutfit v7.5 — Tích hợp hệ thống chọn Skin qua tủ đồ (Wardrobe) ]]
local F = {}
local DEBUG = false  
function F.log(...)
    if DEBUG then print("[AddOutfit]", ...) end
end

local MATCH_CONFIG = {
    outfitRes = 0,        
    hatRes    = 0,        
    maskRes   = 0,
    glassRes  = 0,
    tshirtRes = 0,        
    pantsRes  = 0,        
    shoesRes  = 0,        
    bagRes    = 0,        
    helmetRes = 0,        
    weaponSkins = {},
}

-- Bảng ID các siêu xe (Thêm tự do nếu có ID mới)
local ITEMS = {
    -- ==============================================================================
    -- HỆ THỐNG GỐC CỦA V7.5 (KHÔNG ĐƯỢC XÓA DÒNG NÀY)
    -- ==============================================================================
    703029, 703044, 703046, 703048, 1400010, 1400062, 1400070, 1400083, 1400100, 1400106, 1400112, 1400117, 1400134, 1407917, 1400170, 
    1400172, 1400173, 1400174, 1400175, 1400177, 1400179, 1400180, 1400228, 1400231, 1400233, 1400236, 1400237, 1400238, 1400242, 1400244,
    202408070, 202408071, 202408072, 202408073, 202408074, 202408075,
    1407905, 1407906, 1407907, 1407908, 1407909, 1407910, 1407911, 1407912, 1407913, 1407914, 1407915, 1407916, 1410585,
    -- ==============================================================================
    -- 1. SÚNG NÂNG CẤP (CHỈ LẤY CẤP ĐỘ CAO NHẤT CỦA TỪNG KHẨU SÚNG)
    -- ==============================================================================
    -- [ M416 ]
    1101004163, -- Hoàng Gia Lộng Lẫy - M416 (Cấp 8)
    1101004201, -- Bạch Lân Nhả Ngọc - M416 (Cấp 8)
    1101004209, -- Thủy Triều Dậy Sóng - M416 (Cấp 8)
    1101004218, -- Ma Ảnh - M416 (Cấp 8)
    1101004226, -- Phong Ấn U Minh - M416 (Cấp 8)
    1101004236, -- Lam Sư Đoạt Mệnh - M416 (Cấp 8)
    1101004246, -- Hỏa Liên - M416 (Cấp 8)
    1101004046, -- Băng giá - M416 (Cấp 7)
    1101004062, -- Chú hề - M416 (Cấp 7)
    1101004078, -- Kẻ lang thang - M416 (Cấp 7)
    1101004086, -- Bò Sát Gầm Gừ - M416 (Cấp 7)
    1101004098, -- Tiếng Gọi Hoang Dã - M416 (Cấp 7)
    1101004138, -- Lõi Công Nghệ - M416 (Cấp 7)

    -- [ AKM ]
    1101001174, -- Bạo Chúa Bộ Lạc - AKM (Cấp 8)
    1101001213, -- Đô Đốc Hải Long Tinh - AKM (Cấp 8)
    1101001242, -- Ngày Phán Quyết - AKM (Cấp 8)
    1101001265, -- Thời Quang Khả Biến - AKM (Cấp 8)
    1101001276, -- Huyễn Thần - AKM (Cấp 8)
    1101001063, -- Huyền thoại Seven Seas - AKM (Cấp 7)
    1101001089, -- Băng giá - AKM (Cấp 7)
    1101001103, -- Hóa Thạch - AKM (Cấp 7)
    1101001116, -- Bí Ngô Kinh Dị - AKM (Cấp 7)
    1101001128, -- Long Vương - AKM (Cấp 7)
    1101001143, -- Hải Tặc Vàng - AKM (Cấp 7)
    1101001154, -- Người Giải Mã - AKM (Cấp 7)
    1101001231, -- Thỏ Tinh Nghịch - AKM (Cấp 7)
    1101001249, -- Thánh Quang (Trăng Thần) - AKM (Cấp 7)
    1101001256, -- Thánh Quang (Lông Vũ Hoàng Kim) - AKM (Cấp 7)
    1101001042, -- Ánh kim - AKM (Cấp 6)
    1101001068, -- Hổ gầm gừ - AKM (Cấp 5)

    -- [ SCAR-L ]
    1101003146, -- Gai Tà Ác - SCAR-L (Cấp 8)
    1101003167, -- Ma Vương Huyết Hồn - SCAR-L (Cấp 8)
    1101003227, -- Thiên Điểu - SCAR-L (Cấp 8)
    1101003057, -- Súng nước - SCAR-L (Cấp 7)
    1101003070, -- Bí Ngô Ma Quái - SCAR-L (Cấp 7)
    1101003080, -- Chiến Dịch Vì Ngày Mai - SCAR-L (Cấp 7)
    1101003099, -- Drop Da Bass - SCAR-L (Cấp 7)
    1101003119, -- Tinh thể Hextech SCAR-L (Cấp 7)
    1101003188, -- Cái Ôm Của Chú Hề - SCAR-L (Cấp 7)
    1101003195, -- Thánh Nữ Huyền Ảo - SCAR-L (Cấp 7)
    1101003208, -- Vương Quốc Huyền Ảo - SCAR-L (Cấp 7)
    1101003219, -- Kính Pha Lê - SCAR-L (Cấp 7)
    1101003173, -- Ánh Sáng Hoàng Tộc - SCAR-L (Cấp 5)
    1101003212, -- Mèo Ăn Vặt - SCAR-L (Cấp 3)

    -- [ M762 ]
    1101008081, -- Vị Khách Nổi Loạn - M762 (Cấp 8)
    1101008104, -- Lõi Sao Huyền Ảo - M762 (Cấp 8)
    1101008146, -- Bạch Cốt U Minh - M762 (Cấp 8)
    1101008154, -- Khung Xương - M762 (Cấp 8)
    1101008051, -- Bản Nhạc Tình Yêu - M762 (Cấp 7)
    1101008061, -- Phát Bắn Chí Mạng - M762 (Cấp 7)
    1101008070, -- GACKT MOONSAGA - M762 (Cấp 7)
    1101008116, -- Biểu Tượng Bóng Đá Messi - M762 (Cấp 7)
    1101008126, -- Huyết Rồng - M762 (Cấp 7)
    1101008136, -- Tiên Linh Lưu Ly - M762 (Cấp 7)
    1101008163, -- Cổ Vật Hắc Ám - M762 (Cấp 7)
    1101008026, -- Pony Bé Nhỏ - M762 (Cấp 5)
    1101008036, -- Đóa Sen Phẫn Nộ - M762 (Cấp 5)

    -- [ AUG ]
    1101006062, -- Tinh Linh Băng Giá - AUG (Cấp 8)
    1101006085, -- Hoa Hồng Ma Mị - AUG (Cấp 8)
    1101006075, -- Hỏa Ca - AUG (Cấp 7)
    1101006033, -- Gánh Xiếc Rong - AUG (Cấp 5)
    1101006044, -- Evangelion Angel Thứ 4 - AUG (Cấp 5)
    1101006067, -- Ác Mộng Biển Sâu - AUG (Cấp 5)

    -- [ GROZA ]
    1101005038, -- Ryomen Sukuna - Groza (Cấp 7)
    1101005052, -- Lửa U Minh - Groza (Cấp 7)
    1101005098, -- Godzilla Bốc Lửa - Groza (Cấp 7)
    1101005019, -- Kỵ Binh Rừng Sâu - GROZA (Cấp 5)
    1101005025, -- Đêm Huyền Ảo - GROZA (Cấp 5)
    1101005043, -- Trận Chiến Sắc Màu - Groza (Cấp 5)
    1101005082, -- Lồng Đèn Bí Ngô - Groza (Cấp 5)
    1101005090, -- Di Tích Thượng Cổ - Groza (Cấp 5)
    1101005105, -- Singam Roar - Groza (Cấp 5)

    -- [ QBZ & Mk47 & G36C & Honey Badger & FAMAS & ASM Abakan & ACE32 ]
    1101007046, -- Công Chúa Hắc Ám - QBZ (Cấp 7)
    1101007062, -- Hoa Kiếm Chí Mạng - QBZ (Cấp 7)
    1101007071, -- Thiên Mệnh - QBZ (Cấp 7)
    1101007025, -- Ánh Dương - QBZ (Cấp 5)
    1101007036, -- Càn Quét - QBZ (Cấp 5)
    1101007079, -- Băng Quyền - QBZ (Cấp 5)
    1101009019, -- Thỏ Tinh Quái - Mk47 (Cấp 3)
    1101010029, -- Xung Nhịp Sân Cỏ - G36C (Cấp 5)
    1101012033, -- Cổ Mộc Chiến Khí - Honey Badger (Cấp 7)
    1101012009, -- Sắc Màu Huyền Ảo - Honey Badger (Cấp 5)
    1101012018, -- Thanh Âm Du Dương - Honey Badger (Cấp 5)
    1101012024, -- Honey Badger Mikey (Cấp 5)
    1101100012, -- Đế Vương Thần Vực - FAMAS (Cấp 8)
    1101100018, -- Ảo Ảnh Điện Tử - FAMAS (Cấp 5)
    1101101007, -- Uy Vũ Hắc Điểu - ASM Abakan (Cấp 7)
    1101102025, -- Thủy Quái - ACE32 (Cấp 8)
    1101102041, -- Tiên Tri Điềm Lành - ACE32 (Cấp 8)
    1101102049, -- Thì Thầm Cánh Bướm - ACE32 (Cấp 8)
    1101102007, -- Kamehameha - ACE32 (Cấp 7)
    1101102017, -- Ngọc Bích - ACE32 (Cấp 7)
    1101102032, -- Cáo Tinh Nghịch - ACE32 (Cấp 5)

    -- [ SMG (UZI, UMP45, Vector, Thompson, Bizon, MP5K, P90) ]
    1102001120, -- Băng Giá - UZI (Cấp 8)
    1102001130, -- Xiềng Xích Hỏa Ngục - UZI (Cấp 7)
    1102001024, -- Savagery - UZI (Cấp 6)
    1102001036, -- Vật Tổ Thần Bí - UZI (Cấp 5)
    1102001058, -- Khoảnh Khắc Bất Ngờ - UZI (Cấp 5)
    1102001069, -- UZI Quang Hóa (Cấp 5)
    1102001089, -- Ma Pháp - UZI (Cấp 5)
    1102001103, -- Cam Tươi Mát - UZI (Cấp 5)
    1102001102, -- Máy Ép Trái Cây - UZI (Cấp 5)
    1102002438, -- Song Tử Chiến - UMP45 (Cấp 8)
    1102002446, -- Song Tử Đỏ Thẫm - UMP45 (Cấp 8)
    1102002043, -- Hỏa long - UMP45 (Cấp 7)
    1102002061, -- Ảo Mộng Chết Chóc - UMP45 (Cấp 7)
    1102002136, -- Băng Giá - UMP45 (Cấp 7)
    1102002424, -- Thần Khí Anukhra - UMP45 (Cấp 7)
    1102002053, -- EMP - UMP45 (Cấp 5)
    1102002070, -- Đồ Tể Bạch Kim - UMP45 (Cấp 5)
    1102002090, -- Cuộc Chiến 8-Bit - UMP45 (Cấp 5)
    1102002112, -- Ngày Giáng Sinh - UMP45 (Cấp 5)
    1102002117, -- Ong Bắp Cày - UMP45 (Cấp 5)
    1102002129, -- Con Sóng Lễ Hội - UMP45 (Cấp 5)
    1102002143, -- PUBGM X NewJeans - UMP45 (Cấp 5)
    1102003080, -- Cánh Rồng - Vector (Cấp 7)
    1102003100, -- Tuyết Diệt Ảnh - Vector (Cấp 7)
    1102003020, -- Nanh Dơi Huyết Tộc - Vector (Cấp 5)
    1102003031, -- Hoa Hồng Đêm - Vector (Cấp 5)
    1102003039, -- Gấu Tinh Nghịch - Vector (Cấp 5)
    1102003052, -- Bá Tước Vàng - Vector (Cấp 5)
    1102003065, -- Lưỡi Liềm Vàng - Vector (Cấp 5)
    1102003072, -- Sát Thủ Tối Thượng - Vector (Cấp 5)
    1102003090, -- KMF Lancelot - Vector (Cấp 5)
    1102004018, -- Kẹo ngọt - Thompson (Cấp 5)
    1102004034, -- Máy Chạy Hơi Nước - Thompson (Cấp 5)
    1102004048, -- Tử Đằng - Thompson SMG (Cấp 3)
    1102005064, -- Quang Ảo Điện Tử - PP-19 Bizon (Cấp 7)
    1102005007, -- Tắc Kè - PP-19 Bizon (Cấp 5)
    1102005020, -- Skullcrusher - PP-19 Bizon (Cấp 5)
    1102005041, -- Thần Binh Võ Thuật - PP-19 Bizon (Cấp 5)
    1102005052, -- DP Quantum Quake - Bizon (Cấp 5)
    1102005057, -- Lân Sư - PP-19 Bizon (Cấp 5)
    1102005072, -- Huyết Tế - PP-19 Bizon (Cấp 5)
    1102005078, -- SAKAMOTO SHOP - PP-19 (Cấp 5)
    1102007019, -- PUBGM X QWER - MP5K (Cấp 5)
    1102007022, -- Pixel Cổ Điển - MP5K (Cấp 3)
    1102105012, -- Miêu Nữ Công Nghệ - P90 (Cấp 7)
    1102105028, -- Thiên Mã - P90 (Cấp 7)
    1102105018, -- Móng Vuốt Hoàng Kim - P90 (Cấp 5)

    -- [ SNIPER & MARKSMAN RIFLE (Kar98, M24, AWM, SKS, SLR, Mk14, etc.) ]
    1103001202, -- Băng Yêu - Kar98K (Cấp 8)
    1103001060, -- Dấu nanh Phẫn nộ - Kar98K (Cấp 7)
    1103001079, -- Kukulkan Cuồng Nộ - Kar98K (Cấp 7)
    1103001101, -- Ánh Trăng - Kar98K (Cấp 7)
    1103001129, -- Gackt Moon - Kar98K (Cấp 7)
    1103001146, -- Cá Mập Titan - Kar98K (Cấp 7)
    1103001154, -- Mật Mã Chết Chóc - Kar98K (Cấp 7)
    1103001179, -- Điện Cực Tím - Kar98K (Cấp 7)
    1103001191, -- Hồng Hỏa Diệm - Kar98K (Cấp 7)
    1103001085, -- Đêm Nhạc Rock - Kar98K (Cấp 5)
    1103001160, -- Thợ Săn Tinh Vân - Kar98K (Cấp 5)
    1103001183, -- Nhịp Điệu Mèo Con - Kar98K (Cấp 3)
    1103002030, -- Quyền Trượng Pharaoh - M24 (Cấp 7)
    1103002059, -- Tuần Hoàn Sự Sống - M24 (Cấp 7)
    1103002087, -- Nhịp Điệu Hoàn Mỹ - M24 (Cấp 7)
    1103002106, -- Minh Nguyệt Cấm Vực - M24 (Cấp 7)
    1103002156, -- Bình Minh Bóng Tối - M24 (Cấp 7)
    1103002049, -- Hồ Điệp Phu Nhân - M24 (Cấp 5)
    1103002047, -- Giai Điệu Chí Mạng - M24 (Cấp 5)
    1103002094, -- Công Nghệ Cao - M24 (Cấp 5)
    1103003022, -- Neon - AWM (Cấp 7)
    1103003030, -- Chỉ Huy Chiến Trường - AWM (Cấp 7)
    1103003042, -- Godzilla - AWM (Cấp 7)
    1103003051, -- Đại Long Cầu Vồng - AWM (Cấp 7)
    1103003062, -- Hỏa Phượng Hoàng - AWM (Cấp 7)
    1103003079, -- Huyết Hải Thiên Long - AWM (Cấp 7)
    1103003087, -- Thanh Hoa Xà - AWM (Cấp 7)
    1103003099, -- Hắc Khí - AWM (Cấp 7)
    1103003092, -- Hồng Hoang - AWM (Cấp 5)
    1103004037, -- Quý Bà Đỏ - SKS (Cấp 7)
    1103004046, -- Rừng Thép - SKS (Cấp 5)
    1103004058, -- Năng Lượng Băng Tuyết - SKS (Cấp 5)
    1103004080, -- Khiết Hoa Nở Rộ - SKS (Cấp 5)
    1103004087, -- Giai Điệu Tử Thần - SKS (Cấp 5)
    1103005024, -- Quạ Đen - VSS (Cấp 5)
    1103005048, -- Trinh Sát Tuyết Trắng - VSS (Cấp 3)
    1103009022, -- Mùa Hoa Đào - SLR (Cấp 5)
    1103009037, -- Ngọn Lửa Ma Thuật - SLR (Cấp 5)
    1103009051, -- Ma Mộng - SLR (Cấp 5)
    1103009042, -- Thanh Âm Hải Huyền - SLR (Cấp 3)
    1103006030, -- Sông Băng - Mini14 (Cấp 7)
    1103006046, -- Nét Đẹp Thuần Khiết - Mini14 (Cấp 5)
    1103006058, -- Mèo Chiêu Tài - Mini14 (Cấp 5)
    1103006063, -- Tay Đua Gan Dạ - Mini14 (Cấp 5)
    1103006075, -- Nhịp Chiến Nhanh - Mini14 (Cấp 5)
    1103007028, -- Vương Quốc Rồng - Mk14 (Cấp 8)
    1103007020, -- Sức Mạnh Ngân Hà - Mk14 (Cấp 5)
    1103007038, -- Rồng Sữa Mềm Mại - Mk14 (Cấp 5)
    1103007043, -- Hộp Quà May Mắn - Mk14 (Cấp 5)
    1103012010, -- Khủng Long Ephialtes - AMR (Cấp 8)
    1103012019, -- Hỏa Thần - AMR (Cấp 7)
    1103012031, -- Vô Âm Ly Biệt - AMR (Cấp 7)
    1103012039, -- Đại Chiến Huyễn Sắc - AMR (Cấp 7)
    1103012024, -- Tinh Thể Onyx - AMR (Cấp 5)
    1103100007, -- Thú Săn Mồi - Mk12 (Cấp 5)
    1103102007, -- Chiến Hạm Vũ Trụ - DSR (Cấp 7)
    1103103007, -- Vinh Quang Chiến Binh - M1 Garand (Cấp 7)

    -- [ SHOTGUN & MACHINE GUN (S12K, DBS, M249, DP-28, MG3...) ]
    1104001035, -- Độc Hồn - S686 (Cấp 5)
    1104002022, -- Chạng Vạng - S1897 (Cấp 5)
    1104002049, -- Xung Kích Sắc Màu - S1897 (Cấp 3)
    1104003026, -- S12K GACKT (Cấp 7)
    1104003037, -- Kích Hoạt Nguyên Tử - S12K (Cấp 5)
    1104003046, -- Trái Tim Cyber - S12K (Cấp 5)
    1104004035, -- Chiến Giáp Quái Thú - DBS (Cấp 5)
    1104004041, -- Sandsinger - DBS (Cấp 5)
    1104004051, -- Okarun - DBS (Cấp 5)
    1104004024, -- Báo Sắc Màu - DBS (Cấp 3)
    1104102004, -- Tàn Tích Hoàng Kim - NS2000 (Cấp 3)
    1105001034, -- Pháo Giáng Sinh - M249 (Cấp 7)
    1105001048, -- Nữ Đế Ánh Sáng - M249 (Cấp 7)
    1105001069, -- Vương Quyền Hắc Ám - M249 (Cấp 7)
    1105001020, -- Nữ Hoàng Băng Giá M249 V (Cấp 5)
    1105001054, -- Stargaze Fury - M249 (Cấp 5)
    1105001062, -- Graffiti Đường Phố - M249 (Cấp 5)
    1105001075, -- Cá Mập Thép - M249 (Cấp 4)
    1105002091, -- Huyết Họa - DP28 (Cấp 8)
    1105002018, -- Sát Thủ Bí Ẩn - DP-28 (Cấp 5)
    1105002035, -- Ngọc Long - DP-28 (Cấp 5)
    1105002058, -- Chiến Binh Hàng Hải - DP28 (Cấp 5)
    1105002063, -- Rồng Thần Shenron - DP-28 (Cấp 5)
    1105002071, -- Chiến Sĩ Thần Giáp - DP-28 (Cấp 5)
    1105002076, -- Mèo Số Hóa - DP-28 (Cấp 5)
    1105002083, -- DP-28 Frieren's Staff (Cấp 5)
    1105002096, -- Hồ Tộc - DP-28 (Cấp 3)
    1105010019, -- Chiến Thần Bầu Trời - MG3 (Cấp 7)
    1105010008, -- Thiên Khung - MG3 (Cấp 5)
    1105010026, -- Mina Ashiro - MG3 (Cấp 5)

    -- [ CẬN CHIẾN & VŨ KHÍ KHÁC (Skorpion, Nỏ, Chảo, Dao...) ]
    1106008013, -- Mật Mã Vàng - Skorpion (Cấp 5)
    1106008022, -- Bí Ẩn Tinh Tú - Skorpion (Cấp 3)
    1106011008, -- Rồng Rắn Lên Mây - MP7 Kép (Cấp 5)
    1106011003, -- Thợ Săn Kẹo - MP7 (Cấp 3)
    1107001018, -- Chúa Hề Thịnh Nộ - Nỏ (Cấp 3)
    1107098003, -- Rung Chấn Công Nghệ - MGL (Cấp 3)
    1108001057, -- Săn Rồng - Dao (Cấp 3)
    1108001064, -- Đoản Kiếm Yor SPY×FAMILY (Cấp 3)
    1108001069, -- Ki Sword (Cấp 3)
    1108001081, -- Rìu Godzilla Bốc Lửa (Cấp 3)
    1108001085, -- Kiếm Trung Đoàn Trinh Sát Cấp 3
    1108001098, -- Thương Đảo Ngược Thiên Đường - Dao (Cấp 3)
    1108001104, -- Xích Tay - Dao (Cấp 3)
    1108002059, -- Đinh Ba Thủy Triều Thịnh Nộ (Cấp 5)
    1108004125, -- Hũ Mật Ong - Chảo (Cấp 5)
    1108004160, -- Cá Sấu - Chảo (Cấp 5)
    1108004145, -- Đêm Nhạc Rock - Chảo (Cấp 5)
    1108004283, -- Vinh Quang - Chảo (Cấp 6)
    1108004337, -- Chảo Điện Nguyên Tử (Cấp 6)
    1108004356, -- Gà Rán - Chảo (Cấp 3)
    1108004365, -- Yokai Huyền Bí - Chảo (Cấp 3)
    1108004377, -- Chảo Cánh Cụt Vui Vẻ (Cấp 5)
    1108004416, -- Quạt Vũ Điệu Nóng Bỏng - Chảo (Cấp 3)
    1108005050, -- Rồng Băng Giá - Dao Găm (Cấp 3)

    -- ==============================================================================
    -- 2. FULL SIÊU XE (VIP VEHICLES)
    -- ==============================================================================
    -- [ McLaren ]
    1961007, -- McLaren 570S (Đen)
    1961010, -- McLaren 570S (Trắng)
    1961012, -- McLaren 570S (Hồng)
    1961013, -- McLaren 570S (Vàng Trắng)
    1961014, -- McLaren 570S (Vàng Đen)
    1961015, -- McLaren 570S (Ánh Kim)
    1961147, -- McLaren P1 (Trời Sao)
    1961148, -- McLaren P1 (Hồng Rực Rỡ)
    1961149, -- McLaren P1 (Vàng Núi Lửa)
    1907054, -- Xe Đua Đội McLaren F1 (Điện Tử)
    1907058, -- Xe Đua Đội McLaren F1
    1907059, -- Xe Đua Đội McLaren F1 (Chiến Thắng)

    -- [ Koenigsegg ]
    1961016, -- Koenigsegg Jesko (Xám Bạc)
    1961017, -- Koenigsegg Jesko (Cầu Vồng)
    1961018, -- Koenigsegg Jesko (Bình Minh)
    1961029, -- Koenigsegg One:1 Gilt
    1961030, -- Koenigsegg One:1 Cyber Nebula
    1961031, -- Koenigsegg One:1 Jade
    1961032, -- Koenigsegg One:1 Phoenix
    1903074, -- Koenigsegg Gemera (Xám Bạc)
    1903075, -- Koenigsegg Gemera (Cầu Vồng)
    1903076, -- Koenigsegg Gemera (Bình Minh)

    -- [ Lamborghini ]
    1961020, -- Lamborghini Aventador SVJ Verde Alceo
    1961021, -- Lamborghini Centenario Galassia
    1961024, -- Lamborghini Aventador SVJ Blue
    1961025, -- Lamborghini Centenario Carbon Fiber
    1961144, -- Lamborghini Invencible Rosso Efesto
    1961145, -- Lamborghini Invencible Nebula Drift
    1903079, -- Lamborghini Estoque Oro
    1903080, -- Lamborghini Estoque Metal Grey
    1908066, -- Lamborghini Urus Pink
    1908067, -- Lamborghini Urus Giallo Inti

    -- [ Bugatti ]
    1961041, -- Bugatti Veyron 16.4 (Sắc Màu)
    1961042, -- Bugatti Veyron 16.4 (Vàng)
    1961043, -- Bugatti Veyron 16.4
    1961044, -- Bugatti La Voiture Noire
    1961045, -- Bugatti La Voiture Noire (Hợp Kim)
    1961046, -- Bugatti La Voiture Noire (Chiến Binh)
    1961047, -- Bugatti La Voiture Noire (Tinh Vân)
    1961151, -- Bugatti Bolide (Lưỡi Gương)
    1961152, -- Bugatti Bolide (Bỉ Ngạn)
    1961153, -- Bugatti Bolide (Ảo Ảnh Hồ Băng)

    -- [ Aston Martin ]
    1961048, -- Aston Martin Valkyrie (Luminous Diamond)
    1961049, -- Aston Martin Valkyrie (Racing Green)
    1915005, -- Aston Martin DBS Volante (Deep Cosmos)
    1915006, -- Aston Martin DBS Volante (Celestial Pink)
    1915007, -- Aston Martin DBS Volante (Black-Bronze Satin)
    1908084, -- Aston Martin DBX707 (Neon Purple)
    1908085, -- Aston Martin DBX707 (Quasar Blue)

    -- [ Pagani ]
    1961051, -- Pagani Zonda R (Tricolore Carbon)
    1961052, -- Pagani Zonda R (Bianco Benny)
    1961053, -- Pagani Zonda R (Melodic Midnight)
    1961054, -- Pagani Imola (Grigio Montecarlo)
    1961055, -- Pagani Imola (Crystal Clear Carbon)
    1961056, -- Pagani Imola (Nebula Dream)
    1961057, -- Pagani Imola (Arctic Aegis)

    -- [ Bentley ]
    1961137, -- Bentley Batur (Kim Cương Lấp Lánh)
    1961138, -- Bentley Batur (Tận Cùng Thời Gian)
    1961139, -- Bentley Betayga Azure (Vương Quốc Huyền Ảo)
    1903200, -- Bentley Flying Spur Mulliner (Tinh Vân Xanh)
    1903201, -- Bentley Flying Spur Mulliner (Dòng Chảy Vịnh Hẹp)
    1908094, -- Bentley Betayga Azure (Mưa Hoa)
    1908095, -- Bentley Betayga Azure (Đêm Yên Tĩnh)
    1915008, -- Bentley Continental GTC Mulliner (Mộng Cảnh Lung Linh)
    1915009, -- Bentley Continental GTC Mulliner (Quý Tộc Áo Tím)

    -- [ Maserati ]
    1961038, -- Maserati MC20 Bianco Audace
    1961039, -- Maserati MC20 Rosso Vincente
    1961040, -- Maserati MC20 Sogni
    1908075, -- Maserati Levante Blu Emozione
    1908076, -- Maserati Luce Arancione
    1908077, -- Maserati Levante Neon Urbano
    1908078, -- Maserati Levante Firmamento

    -- [ Dodge / SRT ]
    1961036, -- Dodge Challenger SRT Hellcat - Blaze
    1961037, -- Dodge Challenger SRT Hellcat - Lime
    1961050, -- Dodge Challenger SRT Hellcat Jailbreak - Hellfire
    1961136, -- Dodge Challenger SRT Hellcat - Blaze
    1961150, -- Dodge Challenger SRT Hellcat Jailbreak - Hellfire
    1903088, -- Dodge Charger SRT Hellcat - Fuchsia
    1903089, -- Dodge Charger SRT Hellcat - Tuscan Torque
    1903090, -- Dodge Charger SRT Hellcat Jailbreak - Violet Venom
    1903189, -- Dodge Charger SRT Hellcat - Tuscan Torque
    1903190, -- Dodge Charger SRT Hellcat Jailbreak - Violet Venom
    1908086, -- Dodge Hornet - Scarlet Sting
    1908088, -- Dodge Hornet GLH Concept - Redline
    1908089, -- Dodge Hornet - Sunburst
    1908188, -- Dodge Hornet GLH Concept - Redline
    1908189, -- Dodge Hornet - Sunburst

    -- [ Porsche ]
    1961062, -- Porsche 918 Spyder (Dòng Nước)
    1961063, -- Porsche 918 Spyder (964 Bạc Ánh Kim)
    1961064, -- Porsche 918 Spyder (Hồng)
    1903218, -- Porsche Panamera Turbo S (Lam Ngọc)
    1903219, -- Porsche Panamera Turbo S (Xanh Viper)
    1908108, -- Porsche Cayenne Turbo GT (Đường Đua Rực Lửa)
    1908109, -- Porsche Cayenne Turbo GT (Cam Dung Nham)
    1915021, -- Porsche 911 Carrera 4 GTS Cabriolet (Ngàn Sao)
    1915022, -- Porsche 911 Carrera 4 GTS Cabriolet (Đỏ Ruby)

    -- [ Shelby / Ford ]
    1961058, -- Shelby 427 Cobra (Xanh & Trắng)
    1961059, -- Shelby 427 Cobra (Graffiti Phục Cổ)
    1903210, -- Shelby GT500 (Đen & Đỏ)
    1903211, -- Shelby GT500 (Người Ngoài Hành Tinh Cyber)
    1961068, -- Ford Mustang GTD (Huyền Thoại Xanh Tươi)
    1961069, -- Ford Mustang GTD (Tinh Thần Nước Mỹ)

    -- [ Lotus ]
    1961060, -- Lotus Emira (Rừng Sâu Thẫm)
    1961061, -- Lotus Emira (Lướt Sắc Xanh)

    -- [ Apollo ]
    1961065, -- Apollo EVO (Vàng Rực Rỡ)
    1961066, -- Apollo EVO (Hoàng Hôn)
    1961067, -- Apollo EVO (Băng Giá)
    1903220, -- Apollo Intensa Emozione (Hỏa Ngục Nóng Chảy)
    1903221, -- Apollo Intensa Emozione (Bóng Ma Tím)
    1903222, -- Apollo Intensa Emozione (Quyết Đấu)
    1903223, -- Apollo Intensa Emozione (Bão Tố)

    -- [ SSC Tuatara ]
    1961140, -- Ảo Ảnh Hoa Hồng SSC Tuatara
    1961141, -- Hạc Trời SSC Tuatara
    1961142, -- Đao Bình Minh SSC Tuatara Striker
    1961143, -- Màn Đêm Xanh SSC Tuatara Striker

    -- [ Tesla ]
    1903071, -- Tesla Roadster (Kim Cương)
    1903072, -- Tesla Roadster (Pha Lê Tím)
    1903073, -- Tesla Roadster (Xanh Biển Cả)

    -- [ Ducati / Motor VIP ]
    1901073, -- DUCATI Panigale V4S
    1901074, -- Ducati Panigale V4S Black Phantom
    1901075, -- Ducati Panigale V4S Crimson Storm
    1901076, -- Ducati Panigale V4S Swift Mirage

    -- ==============================================================================
    -- 3. FULL BAY DÙ (DÙ RƠI, TÀU LƯỢN, VÁN TRƯỢT BAY)
    -- ==============================================================================
    -- [ DÙ (Parachutes) ]
    1401000, -- New Years Blessing Parachute
    1401001, -- Happy New Year Parachute
    1401002, -- Dù Xương Đỏ
    1401003, -- Dù tiểu quỷ tinh nghịch
    1401005, -- Dù nhện biến hình
    1401006, -- Dù Mùa 5
    1401007, -- Dù sinh nhật
    1401008, -- Dù Sếu Vàng
    1401009, -- Dù Quỷ Đỏ
    1401010, -- Dù hoa bách thảo
    1401011, -- Dù anh đào
    1401012, -- Dù Campus Tournament
    1401013, -- Dù Joker
    1401014, -- Dù chú hề
    1401015, -- Carabao Parachute
    1401016, -- Orange Life Parachute
    1401017, -- Dù ưng vàng
    1401018, -- Dù Quán quân Mùa 8
    1401019, -- Dù Đội trưởng Ryan
    1401020, -- Dù kẻ lang thang
    1401021, -- Dù cung trăng
    1401022, -- OPPO F11 PRO SURVIVOURS PARACHUTE
    1401023, -- Dù lãnh chúa Sekigahara (Vuông)
    1401024, -- Dù Đồng Minh Loot Thính
    1401025, -- Dù Đêm Mê Hoặc (Vuông)
    1401026, -- Dù cát tường
    1401027, -- Dù PMCO
    1401028, -- Dù Quán quân Mùa 7
    1401029, -- Dù sinh nhật rực rỡ
    1401031, -- Dù Quán quân Mùa 6
    1401032, -- Dù Dao Găm Đỏ
    1401033, -- Dù WALKER
    1401034, -- Dù Phù Thủy Băng Giá
    1401035, -- Dù người thách đấu
    1401036, -- Dù BAPE X PUBGM CAMO
    1401037, -- Dù Godzilla (Trắng)
    1401038, -- Dù Godzilla (Vàng)
    1401039, -- Dù Godzilla (Xanh)
    1401040, -- Dù Monarch
    1401041, -- Dù Cà Ri
    1401043, -- Dù Người Gác Đêm
    1401044, -- Dù hoa hồng đen
    1401045, -- Dù Mèo May Mắn
    1401046, -- Dù Đêm u ám
    1401047, -- Dù Cá Voi Sát Thủ
    1401048, -- Dù thủy quái Kraken
    1401050, -- Dù giai điệu âm nhạc
    1401051, -- Dù OPPO Reno
    1401052, -- Dù OPPO VOOC
    1401053, -- Dù Đêm Mê Hoặc
    1401054, -- Dù Chú Heo Tinh Nghịch
    1401055, -- Dù Red (Dài)
    1401056, -- PMJC Parachute
    1401057, -- PMSC Parachute
    1401059, -- Dù Quán quân Draconian
    1401060, -- Dù lãnh chúa Sekigahara
    1401061, -- Dù Tiểu Quỷ
    1401062, -- Dù Quán quân Mùa 9
    1401063, -- Dù Quán quân Mùa 10
    1401064, -- Dù Mèo Đen
    1401065, -- Dù Gà trống
    1401066, -- Dù Mọt Sách Băng Giá
    1401067, -- Dù Người Giảm Đau #11
    1401068, -- Super Power Parachute
    1401071, -- Dù Luân Hồi Vô Tận
    1401072, -- Dù Chúa Tể Muôn Loài
    1401074, -- Dù Bí Ngô Kinh Dị
    1401085, -- Dù Gà Thơm Ngon
    1401086, -- Dù Quán quân Mùa 11
    1401087, -- Dù Hoa Sen Máu
    1401088, -- Dù Hành Tinh Trôi Dạt
    1401089, -- Dù Quán Quân Mùa 12
    1401090, -- Dù Ninja Sát Thủ
    1401091, -- Dù Neko Sakura
    1401092, -- Dù Người Tiên Phong
    1401094, -- Dù Fantasy Girl
    1401095, -- Dù Tranh Vẽ Chiến Trường
    1401096, -- Dù Người Phán Quyết
    1401097, -- Dù Africa Pride
    1401098, -- Dù Africa Unite
    1401100, -- Dù Cậu Vàng
    1401102, -- Dù đặc vụ PMSC World Cup
    1401103, -- Dù Quân Đoàn Thất Lạc
    1401104, -- Dù Giải Đấu PMCO
    1401106, -- Dù Trung Úy Vũ Trụ
    1401107, -- Dù Đầy Tớ Huyết Nha
    1401108, -- Dù Street Dancer 3
    1401109, -- Dù Unique KingCard
    1401111, -- Dù Bánh Ú
    1401112, -- Dù Gào Thét
    1401113, -- Dù Thủ Vệ Tự Do
    1401115, -- Dù Kẹo Ngọt
    1401117, -- Dù Cao Bồi Viễn Tây
    1401119, -- Dù Giáp Samurai
    1401122, -- Incredible Parachute
    1401124, -- Dù Warrior
    1401125, -- Dù Quý Cô Gothic
    1401127, -- Dù Thần Thoại Ả Rập
    1401128, -- Dù Nhà Vô Địch Arena
    1401129, -- Dù Quán Quân Mùa 13
    1401130, -- Dù Gorilla
    1401131, -- Dù PMGC
    1401133, -- Dù Mùa 15
    1401134, -- Dù Tulip
    1401135, -- Dù Ác Ma Cuồng Nộ
    1401137, -- Dù Mùa 14
    1401138, -- Dù Pro League (Vàng)
    1401139, -- Dù Pro League (Bạc)
    1401140, -- Dù Lạc Đà Bảnh Bao
    1401141, -- Dù Gà Rán
    1401142, -- Dù CLB Hoàng Gia
    1401145, -- Dù Bảy Sắc
    1401146, -- Dù Mountain Dew
    1401147, -- Dù Tư Tế Tối Cao
    1401148, -- Dù Idol
    1401149, -- Dù Dang Rộng Đôi Cánh
    1401150, -- Dù Chiến Binh Thép
    1401151, -- Dù Quán Quân Mùa 16
    1401152, -- Dù Liềm Tử Thần
    1401153, -- Dù emoji Thỏa Mãn
    1401154, -- Dù emoji
    1401155, -- Dù emoji Vui Nhộn
    1401156, -- Dù Qualcomm
    1401157, -- Dù Điểm Sơ Tán
    1401159, -- Dù Lãnh Chúa Độc Tài
    1401160, -- Dù Kẹp Hạt Dẻ Vui Vẻ
    1401161, -- Dù Long Vương
    1401163, -- Dù Giáp Chiến Thần
    1401164, -- Dù Giai Điệu Yêu Thương
    1401165, -- Dù Quán Quân Mùa 17
    1401167, -- Dù Ánh Trăng Huyền Bí
    1401168, -- Dù Tiệc Disco
    1401169, -- Dù Quán Quân Mùa 18
    1401170, -- Dù Tuyết Anh Đào
    1401171, -- Dù Tổ Ong
    1401174, -- Dù Quán Quân Mùa 19
    1401177, -- Dù Quán Quân C1S1
    1401178, -- Dù Băng Cát Sét
    1401179, -- Dù El Diablo
    1401181, -- Chúa Tể Băng Giá - Dù
    1401182, -- Dù Kẻ Săn Mồi Biển Xanh
    1401183, -- Dù Mộng Điệp
    1401184, -- Dù Bọ Cánh Cứng
    1401186, -- Dù Rùa và Thỏ
    1401187, -- Dù Nhịp Bước Mạnh Mẽ
    1401188, -- Dù PMPL Mùa Xuân 2021
    1401189, -- Dù GodzillaVsKong
    1401190, -- Dù Hành Trình Kỳ Diệu
    1401191, -- Dù Dấu Ấn Vũ Trụ
    1401192, -- Dù Đầu Bếp Gà
    1401193, -- Dù Nghệ Thuật Sắc Màu
    1401194, -- Dù Aerial Punk Rich Brian
    1401195, -- Dù OPPO
    1401196, -- Dù BUG
    1401197, -- Dù Chúa Tể Bánh Răng
    1401198, -- Dù Xiaomi
    1401200, -- Dù Đôi Mắt Biển Sâu
    1401201, -- Dù OnePlus
    1401204, -- Dù foodpanda
    1401205, -- Dù PMPL Mùa Thu 2021
    1401208, -- Dù Thành Phố Trên Không
    1401209, -- Dù Bóng Ma Tương Lai
    1401210, -- Dù Mật Thám Cơ Khí
    1401212, -- Dù Thành Phố Sắc Màu
    1401213, -- Dù Súng Hoa Hồng
    1401215, -- Dù Băng Giá
    1401216, -- Dù Bản Đồ Kho Báu
    1401217, -- Dù Cơn Sốt Giáng Sinh
    1401218, -- Dù Họa Tiết Vàng
    1401219, -- Dù Vương Quốc Vàng
    1401220, -- Dù Hoàng Hôn Rực Rỡ
    1401221, -- Dù Bồ Câu Trắng
    1401222, -- Dù Vòng Xoay Thời Gian
    1401223, -- Dù Zong
    1401224, -- Dù Quán Quân C1S2
    1401225, -- Dù Quán Quân C1S3
    1401227, -- Dù Đại Hạ Giá
    1401228, -- Dù Lãng Khách Thời Thượng
    1401231, -- Dù PMGC 2021
    1401232, -- Dù Liverpool FC
    1401233, -- Dù Đột Phá
    1401234, -- Dù Voi Sắc Màu
    1401235, -- Dù Hợp Tác Egor Kreed
    1401236, -- Gackt Moon Parachute
    1401237, -- Dù Dune
    1401238, -- Dù Guruh Gundala
    1401239, -- Dù C2S4
    1401240, -- Dù Baby Shark
    1401241, -- Dù JAPAN LEAGUE S2
    1401242, -- Dù Đầu Bếp Quái Thú
    1401243, -- Dù Bá Chủ Đại Dương
    1401244, -- Dù C2S5
    1401245, -- Dù Nữ Hoàng Điện Tử
    1401246, -- Dù Nhâm Dần
    1401247, -- Dù Sắc Xuân
    1401248, -- Dù Jujutsu Kaisen
    1401249, -- Dù Shiba Inu
    1401250, -- Dù Motorola
    1401252, -- Dù Trận Chiến Trendy
    1401254, -- Dù DJ Cá Tính
    1401255, -- Dù Chị Chị Em Em
    1401256, -- Dù Graffiti Neon
    1401257, -- Dù C2S6
    1401258, -- Dù Người Nhện: Không Còn Nhà
    1401259, -- Dù Sát Thủ Thời Không
    1401260, -- Dù Vùng Đất Hoang
    1401261, -- Dù Sắc Màu
    1401262, -- Dù Lễ Hội Sắc Màu
    1401263, -- Dù Rạp Xiếc Thần Kỳ
    1401264, -- Dù Thiếu Nữ Tóc Đỏ
    1401265, -- Dù Bộ Đôi Hoàn Hảo
    1401266, -- Dù Thiếu Nữ Song Sinh
    1401267, -- Dù Cánh Cổng Kỳ Dị
    1401268, -- Dù Thiếu Nữ Anime
    1401269, -- Dù Gà Chiến Đấu
    1401270, -- Dù Nến Xanh
    1401271, -- Dù Hồn Ma Nghịch Ngợm
    1401272, -- Dù Thiếu Nữ Cầu Nguyện
    1401273, -- Dù Ma Nữ Đáng Yêu
    1401274, -- Dù Evangelion NERV
    1401275, -- Dù Chị Em Song Sinh
    1401276, -- Dù PMPL Mùa Xuân 2022
    1401277, -- Dù Gấu Teddy GB
    1401278, -- Dù Sư Tử Thời Trang
    1401280, -- Dù Kỷ Niệm Tuổi Thơ
    1401281, -- Dù C3S7
    1401282, -- Dù Mèo Khổng Lồ
    1401283, -- Dù Butterfinger
    1401284, -- Siêu Dù Nhảy
    1401285, -- Dù Đồng Minh Mùa Hè
    1401286, -- Dù Sóc Chuột
    1401287, -- Dù Hỏa Diệm Ma Giáp
    1401289, -- Dù Heartrocker
    1401290, -- Dù Sư Tử Lưỡng Hà
    1401291, -- Dù realme
    1401292, -- Dù Lil Burger
    1401294, -- Dù Dòng Sông Mộng Mơ
    1401295, -- Dù C3S8
    1401296, -- Dù Đêm Của Phép Màu
    1401298, -- Dù Vinh Quang
    1401299, -- Dù Bản Đồ Sao
    1401300, -- Dù Chúa Tể Gai Độc
    1401301, -- Dù Bóng Ma Và Nàng
    1401302, -- Dù Gai Bé Bỏng
    1401303, -- Dù Uqabi
    1401308, -- Dù Phù Thủy Băng Giá
    1401309, -- Dù Tốc Độ Cực Hạn
    1401310, -- Dù PMWI 2022
    1401311, -- BGMI Esports Parachute
    1401312, -- PMJL SEASON3 Parachute
    1401313, -- PMPS 2022 Parachute
    1401314, -- Dù Chiến Binh Ngưu
    1401315, -- Dù Quyền Lực Tối Thượng
    1401316, -- Dù Đội Bóng Ả Rập
    1401317, -- Dù Ngàn Sao Rực Rỡ
    1401318, -- Dù Pháp Sư Thiên Văn
    1401319, -- Dù C3S9
    1401320, -- Dù BoBoiBoy
    1401323, -- Dù Đường Đua Hoang Dã
    1401324, -- Dù Tuần Lộc Trắng
    1401325, -- Dù Rìu Hoàng Kim
    1401326, -- Dù Vàng Huyền Bí
    1401330, -- Dù Du Hành Tinh Vân
    1401332, -- Dù Mèo Tuyết
    1401334, -- Dù KFC
    1401335, -- Dù Thủy Sư Cuồng Nộ
    1401336, -- Dù Sọ Nham Thạch
    1401337, -- Dù Bá Chủ Bầu Trời
    1401338, -- Dù Grubhub
    1401339, -- Dù AFA
    1401340, -- Dù Huyền Thoại Siêu Sao Messi
    1401343, -- Dù PMGC 2022
    1401345, -- Dù Bản Đồ Kho Báu
    1401346, -- Dù Nobru
    1401347, -- Dù Sony
    1401349, -- Dù Đột Kích Trên Không
    1401351, -- Dù Nữ Hiệp
    1401353, -- Dù Chú Hề Quỷ Quyệt
    1401355, -- Dù Lý Tiểu Long
    1401356, -- Dù Cặp Đôi Diễn Võ
    1401357, -- Dù Donkey King
    1401360, -- Dù Pro League
    1401361, -- Dù Kế Hoạch Đỏ Thẫm
    1401362, -- Dù C4S11
    1401363, -- Dù Bản Đồ Vũ Trụ
    1401364, -- Dù BESHADOW
    1401365, -- Dù Nguồn Sáng Vinh Quang
    1401366, -- Dù Ký Ức Xưa
    1401367, -- Dù Bugatti
    1401368, -- Dù Hóa Thạch Khủng Long
    1401369, -- Dù Trốn Thoát T-Rex
    1401370, -- Dù Dragon Ball Super
    1401371, -- Dù C4S12
    1401372, -- Dù Huyết Rồng
    1401373, -- UNIVERSTAR BT21 Parachute
    1401374, -- Dù HUAWEI AppGallery
    1401375, -- Dù PMWI 2023
    1401376, -- Dù C5S13
    1401377, -- Dù Thỏ Disco
    1401378, -- Dù Aston Martin
    1401379, -- Dù Mùa Hè Trên Bãi Biển
    1401380, -- Dù C5S14
    1401381, -- Dù C5S15
    1401382, -- Dù PMGC 2023
    1401383, -- Dù KFC
    1401385, -- Dù Yeti Khổng Lồ
    1401386, -- Dù Pagani
    1401387, -- Dù Báo Sắc Màu
    1401388, -- Dù Bé Sóc Đáng Yêu
    1401389, -- Dù Kỳ Giông Hồng
    1401390, -- RS Swagster Parachute
    1401391, -- Dù Gấu Trúc Ngọt Ngào
    1401392, -- Dù Chiến Binh Hoa Hồng
    1401393, -- Dù Cuộc Chiến Chính Nghĩa
    1401394, -- Dù LINE FRIENDS
    1401395, -- Dù Hồ Ly Thần Bí
    1401396, -- Dù Zanmang Loopy
    1401397, -- Hardik Sky Parachute
    1401398, -- Dù C6S16
    1401399, -- Dù Bóng Ma Quyến Rũ
    1401400, -- Dù Bảo Hộ Hoàng Gia
    1401401, -- Dù Bentley
    1401402, -- SPY×FAMILY Dù
    1401403, -- Dù Nhật Thực
    1401404, -- Dù Chiến Sĩ Thần Giáp
    1401405, -- Dù C6S17
    1401406, -- Dù Giai Điệu Mèo Con
    1401407, -- Dù Thành Phố Hỗn Loạn
    1401408, -- Dù Đôi Cánh Cận Vệ
    1401409, -- Dù Thiết Mã
    1401410, -- Dù Bay Lướt Vũ Trụ
    1401411, -- Dù C6 S18
    1401412, -- Dù Nữ Đế Hắc Ám
    1401413, -- Dù Hợp Tác Lamborghini
    1401416, -- Dù Tượng Đá Cổ Xưa
    1401417, -- Dù Đại Dương Xanh
    1401418, -- KAKAO FRIENDS Parachute
    1401419, -- Dù Infinix GT
    1401420, -- Dù Esports World Cup 2024
    1401421, -- Dù C7S19
    1401422, -- Dù Thỏ Tinh Quái
    1401423, -- Dù Hợp Tác VW
    1401424, -- Dù Miêu Linh Sắc Màu
    1401425, -- Dù Hắc Long Ma Nhãn
    1401426, -- Dù Âm Dương
    1401427, -- NieR:Automata Parachute
    1401428, -- Dù Đam Mê Esports
    1401429, -- Dù C7S20
    1401430, -- Dù Venom: Kèo Cuối
    1401431, -- Dù Bộ Tộc Ngân Hà
    1401432, -- Dù Tuần Lộc Hoàng Gia
    1401433, -- Dù McLaren
    1401434, -- Dù PMGC 2024
    1401435, -- Dù lượn Sói Tuyết
    1401436, -- Dù lượn Bóng Nước
    1401437, -- Dù lượn C7S21
    1401438, -- Dù Cá Koi Xuân Sắc
    1401439, -- Dù Đại Bàng
    1401440, -- Dù Hoa Hồng Bóng Đêm
    1401441, -- Opanchu Parachute
    1401442, -- Neon Drop BE 6 Parachute
    1401443, -- Dù C8S22
    1401444, -- Dù Lượn Hắc Cốt
    1401445, -- Dù Cực Quang Tinh Tú
    1401446, -- Godzilla vs. Dù Destoroyah
    1401447, -- Dù Thỏ Bồng Bềnh
    1401448, -- Parachute(Frieren&Fern)
    1401449, -- Dù C8S23
    1401450, -- Dù Lượn Mã Số Hóa 
    1401451, -- Dù Lượn Khuếch Đại Sắc Màu
    1401452, -- Dù Hợp Tác Shelby
    1401453, -- Dù Ráng Chiều Rực Cháy
    1401454, -- Dù Attack on Titan
    1401455, -- Dù Cơ Khí 
    1401456, -- Mountain Dew Neon Shard Parachute
    1401457, -- Dù C8S24
    1401458, -- Dù Vũ Trụ
    1401459, -- Dù Transformers
    1401460, -- Dù Thần Mệnh
    1401461, -- Dù Cún Yêu
    1401462, -- Bbangbbang's diary Parachute
    1401463, -- Realme Parachute
    1401464, -- Dù Infinix GT
    1401465, -- Dù C9S25
    1401466, -- Dù Ác Quỷ
    1401467, -- Dù Kaiju No. 8
    1401468, -- Dù TEAM SONIC
    1401469, -- Dù Hồ Điệp Lấp Lánh
    1401470, -- Dù Lotus
    1401471, -- Dù Bông Xù
    1401472, -- Dù Gen Hoàn Hảo
    1401473, -- Tokyo Revengers Parachute
    1401474, -- Sky Striker Parachute
    1401475, -- Dù C9S26
    1401476, -- Dù Lượn Gấu Ngọt Ngào
    1401477, -- Dù Balenciaga
    1401478, -- Dù Lượn Tuyết Hàn
    1401479, -- Dù Porsche
    1401480, -- Dù Hắc Linh
    1401481, -- Dù Chồn Chill
    1401482, -- TV Anime DAN DA DAN Parachute
    1401483, -- Dù C9S27
    1401484, -- Dù Lượn Shuriken
    1401485, -- Dù Bóng Ma Anh Quốc
    1401486, -- Dù The King of Fighters
    1401487, -- Dù Lượn Vũ Khúc
    1401488, -- Dù Bảo Thạch
    1401489, -- Dù Chuỗi Mùa Giải (2026H1)
    1401490, -- Dù S28
    1401491, -- Dù Trò Chơi Chúa Hề Lém Lĩnh
    1401492, -- Dù Apollo
    1401493, -- Dù Hacker Lạnh Lùng
    1401494, -- Dù Hội Tụ Đa Chiều
    1401495, -- Catch! Teenieping Parachute
    1401496, -- SAKAMOTO TARO Parachute
    1401497, -- Nakiri Ayame Parachute
    1401498, -- Dù S29
    1401499, -- Toxic Parachute
    1401500, -- Dù Red (Tròn)
    1401511, -- Dù Mèo Tinh Nghịch
    1401513, -- Dù San Martin FC
    1401515, -- Dù Mắt Quỷ
    1401516, -- Dù Sóng Đêm
    1401517, -- Dù Quả Quýt
    1401519, -- Dù Gấu Ngáy Ngủ
    1401520, -- Dù Hậu Duệ Đế Vương
    1401521, -- Dù Mây Cuộn
    1401526, -- Dù Hoa Văn Tráng Lệ
    1401527, -- Dù Trái Tim Biển Cả
    1401528, -- Dù Hành Tinh Mẹ
    1401529, -- Dù Hoàng Tử Ánh Kim
    1401530, -- Dù Giáp Gai
    1401531, -- Dù Vùng Nguy Hiểm
    1401532, -- Dù Ốc Biển
    1401534, -- Dù Vịt Vàng B.Duck
    1401538, -- Dù Thỏ Dịu Dàng
    1401540, -- Dù Yeti
    1401541, -- Dù Pixel Sắc Màu
    1401542, -- Dù Mỹ Vị
    1401543, -- Dù I Love Tao Kae Noi
    1401544, -- Dù Vẹt Baby
    1401545, -- Dù U.F.O
    1401546, -- Dù Baby Shark
    1401547, -- Dù Gấu Nhồi Bông
    1401548, -- Dù Mèo Nghiêm Túc
    1401549, -- Dù Vinh Quang Trường Tồn
    1401551, -- Dù Nữ Vương Khôi Giáp
    1401554, -- Dù Khủng Long Pixel
    1401555, -- Dù Cánh Bướm Hoàng Gia
    1401556, -- Dù Hành Trình Ngọt Ngào
    1401610, -- Dù Chúc Mừng Sinh Nhật
    1401611, -- Dù Sân Khấu Lấp Lánh
    1401613, -- Dù Thẩm Phán Anubis
    1401615, -- Dù Thần Horus
    1401616, -- Dù One Plus
    1401617, -- Dù Sư Tử Hống
    1401618, -- Dù Facebook
    1401619, -- Dù Bùa Hộ Mệnh Pharaoh
    1401620, -- Dù Pharaoh (Xanh)
    1401621, -- Dù Huyết Nha
    1401622, -- Dù LINE FRIENDS
    1401623, -- Dù PMNC 2021
    1401624, -- Dù Poseidon
    1401625, -- Dù Công Chúa Bộ Lạc
    1401628, -- Dù Phượng Hoàng Adarna Ảo Diệu
    1401629, -- Dù Thiếu Nữ Sáng Thế
    1401811, -- Giannis Parachute
    1401813, -- Dù Hành Trình Anh Hùng
    1401814, -- Dù Rock 'n' Roll
    1401815, -- Dù Chỉ Huy Chiến Trường
    1401816, -- Dù BURGER KING
    1401817, -- Dù Chiến Binh Huyết Ưng
    1401820, -- Dù Cá Chuồn
    1401822, -- Dù Quái Thú Đầm Lầy
    1401823, -- Dù Lãnh Chúa Phong
    1401824, -- Dù Hộp Quà
    1401826, -- Dù - Mối Tình Đầu
    1401827, -- Dù Nữ Hoàng Cà Phê
    1401828, -- Dù Vệ Binh Cổ Đại
    1401829, -- Dù Cơn Giận Của Thần
    1401832, -- Dù C4S10
    1401833, -- Dù Quái Thú Mê Cung
    1401835, -- Dù Poker Đối Kháng
    1401836, -- Dù Trò Chơi Chú Hề
    1401837, -- Dù Huyễn Ảnh
    1401838, -- Dù BLUE LOCK
    1401839, -- Dù Ford
    1401840, -- Dù Harley-Davidson®
    1401841, -- Dù Hoa Hồng Cốt
    1401842, -- Dù Song Tử
    1401843, -- Dù Lượn Vòng Nguyệt Quế
    1401844, -- Parachute(Pubniku)
    1401845, -- Dù S30
    1401846, -- Dù Sự Kiện Trial of Fire

    -- [ TÀU LƯỢN / VÁN TRƯỢT / THIẾT BỊ BAY (Gliders/Hoverboards) ]
    4151001, -- Dù (Xanh)
    4151002, -- Hiệu ứng nhảy dù (Vàng)
    4151003, -- Khói Lượn Dù (Hồng)
    4151004, -- Khói lượn xanh
    4151006, -- Khói lượn cầu vồng
    4151010, -- Thiết bị bay Bằng Chíu
    4151012, -- Ván Trượt Chu Kỳ
    4151013, -- Ván Trượt Tuyết
    4151014, -- Ván trượt CHU KỲ 2
    4151015, -- Khói Lượn Dù Chúc Mừng (3 màu)
    4151017, -- Ván trượt Trái Tim Rừng Xanh
    4151018, -- Ván trượt Sinh Nhật
    4151019, -- Tàu Lượn Chiến Thần Tình Yêu
    4151020, -- Ván Trượt Cảnh Vệ C3
    4151021, -- Tàu Lượn Sứ Giả Của Thần
    4151022, -- Tàu Lượn Cánh Vàng
    4151023, -- Ván Trượt Hợp Tác Messi
    4151024, -- Tàu Lượn Giáo Sĩ Đỏ Thẫm
    4151025, -- Tàu Lượn Diều Giấy
    4151026, -- Ván Trượt Đại Sư Võ Hồn
    4151027, -- Ván Trượt Cycle 4
    4151028, -- Ván Trượt Giọt Lệ Huyết
    4151029, -- Tàu Lượn Nữ Đế Ánh Sáng
    4151030, -- Tàu Lượn Ma Vương Huyết Hồn
    4151031, -- Tàu Lượn Khủng Long Túi Tiền
    4151032, -- Tàu Lượn Cánh Rồng Đỏ Thẫm
    4151034, -- Cân Đẩu Vân
    4151035, -- Tàu Lượn Giao Hưởng Gió
    4151036, -- Ván Trượt Máy Dập Sóng
    4151037, -- Ván Trượt CYCLE 5
    4151038, -- Dù Lượn Ngọc Trai Tuyệt Hảo
    4151040, -- Ván trượt Thợ Săn Điện Quang
    4151041, -- Dù Lượn Xương Xanh
    4151042, -- Tàu Lượn Công Chúa Công Nghệ
    4151043, -- Tàu Lượn Công Chúa Công Nghệ
    4151044, -- Ván Trượt Cá Mập
    4151045, -- Dù Lượn Mùa Đông Hoàng Gia
    4151046, -- Ván Trượt Lưỡi Dao Trời Xanh
    4151056, -- Dù Lượn Mùa Đông Hoàng Gia
    4151057, -- Ván Trượt Hỏa Hồ Ly
    4151058, -- Dù Lượn LINE FRIENDS
    4151059, -- Ván Trượt Xuyên Mây
    4151060, -- Dù Lượn Xà Kim
    4151061, -- Ván Trượt CYCLE 6
    4151062, -- Khói Lượn Dù Zanmang Loopy
    4151063, -- SPY×FAMILY Tàu Lượn Bond
    4151064, -- Dù Lượn Thiên Sứ
    4151065, -- Dù Lượn Thiên Sứ
    4151066, -- Dù Lượn Đế Vương Thần Vực
    4151067, -- Dù Lượn Kính Vạn Hoa
    4151068, -- Tàu Lượn Chúa Tể Gai Độc
    4151069, -- Tàu Lượn Tinh Vân Sấm Sét
    4151070, -- Tàu Lượn Kỵ Binh Thần Giáp
    4151071, -- Dù Lượn Vệ Thần Tình Ái
    4151072, -- Dù Lượn Ngao Du Vũ Trụ
    4151073, -- Dù Lượn Neon Huyền Bí
    4151074, -- PUBGM X NewJeans Glider
    4151075, -- Dù Lượn Vệ Thần Tình Ái
    4151076, -- Tàu Lượn Cửu Phong Thiên Tôn
    4151077, -- Máy Bay
    4151078, -- Tàu Lượn Hải Mã Sắt
    4151079, -- Tàu Lượn Đôi Cánh Thế Giới Ngầm
    4151080, -- Ván Trượt Cycle 7
    4151083, -- Dù Lượn Long Cốt
    4151084, -- Hồng Hỏa Diệm - Kar98 (Cấp 8)
    4151085, -- Dù Lượn Cánh Thép Xuyên Không
    4151086, -- DP Drift Parachute
    4151087, -- Dù Lượn Long Cốt
    4151089, -- Dù Lượn Hắc Điểu 
    4151090, -- Dù Lượn Giấc Mộng Ngọt Ngào
    4151091, -- Tàu Lượn Nhà Khám Phá Vũ Trụ
    4151092, -- Dù Lượn Lam Sư Tinh Hà
    4151093, -- Dù Lượn Ngọc Lang Thiên Giới
    4151094, -- Ván Trượt CYCLE 8
    4151095, -- Dù Lượn Đôi Cánh Anukhra
    4151096, -- Dù Lượn Đôi Cánh Pharaoh
    4151097, -- Tàu Lượn Siêu Thú Ghidorah
    4151098, -- Dù Lượn Thời Quang Khả Biến
    4151099, -- Dù Lượn Vương Quyền Hắc Ám
    4151103, -- Dù Lượn Chiến Xa Tinh Tú
    4151104, -- Tàu Lượn Thiết Bị ODM
    4151105, -- Dù Lượn Định Mệnh Huyết Chú
    4151106, -- Dù Lượn Quang Ảo Điện Từ 
    4151107, -- Dù Lượn Chiến Xa Tinh Tú
    4151108, -- Tàu Lượn Laserbreak
    4151109, -- Tàu Lượn Băng Thần
    4151110, -- Tàu Lượn Long Thánh
    4151111, -- Tàu Lượn Thợ Săn Phản Lực
    4151112, -- Tàu Lượn Tà Thần Mỹ Quang
    4151113, -- Ván Trượt CYCLE 9
    4151114, -- Tàu Lượn Long Thánh
    4151115, -- Tàu Lượn Băng Thần
    4151117, -- Tàu Lượn Preondactyl
    4151118, -- Dù Lượn Hồ Điệp Lấp Lánh
    4151119, -- Dù Lượn Chổi Phép Thuật
    4151120, -- Dù Lượn Long Kính
    4151121, -- Mikey Glider
    4151122, -- Dù Lượn Hồ Điệp Lấp Lánh
    4151123, -- Tàu Lượn Băng Linh Lưu Ly
    4151124, -- Tàu Lượn Huyết Dực Tử Thần
    4151125, -- Tàu Lượn Vệ Binh Ngân Hà
    4151126, -- Tàu Lượn Giải Trí
    4151127, -- Tàu Lượn Linh Mộc Vĩnh Cửu
    4151128, -- Tàu Lượn Thần Quang
    4151129, -- Ván Trượt Chuỗi Mùa Giải (2026H1)
    4151130, -- Tàu Lượn Nue
    4151131, -- Tàu Lượn Phượng Hoàng Đế Vương
    4151132, -- Tàu Lượn Huyết Dực Hắc Điểu
    4151133, -- Tàu Lượn Dịch Chuyển Không Gian
    4151134, -- Dù Lượn Đa Vũ Trụ
    4151135, -- SAKAMOTO TARO Glider
    4151138, -- Tàu Lượn Sấm Sét Đỏ
    4151139, -- Tàu Lượn Hư Không
    4151140, -- Tàu Lượn Song Tử
    4151141, -- Tàu Lượn Cerberus
    4151142, -- Tàu Lượn Ngọc Trai
    4151143, -- Tàu Lượn Song Tử
    202408087,
    202408061,
    1102001001,
    4152031, -- Tàu Lượn Ma Vương Huyết Hồn
    4152035, -- Cân Đẩu Vân
    4152036, -- Windborne Euphony Glider
    4152037, -- Ván Trượt Máy Dập Sóng
    4152038, -- Ván Trượt CYCLE 5
    4152039, -- Tàu Lượn Ngọc Trai Tuyệt Hảo
    4152041, -- Boxerbolt Hoverboard (Shop)
    4152042, -- Blueyonder Glider
    4152043, -- Agile Charmer Glider
    4152044, -- Agile Charmer Glider
    4152045, -- Chilly Perch Glider
    4152046, -- Foxy Flare Hoverboard
    4152058, -- LINE FRIENDS Glider (Shop)
    4152059, -- Cloud Piercer Hoverboard (Shop)
    4152060, -- Golden Wings Glider (Shop)
    4152061, -- CYCLE 6 Skateboard (Shop)
    4152063, -- Tàu Lượn Bond SPY×FAMILY (Cửa Hàng)
    4152066, -- Dù Lượn Đế Vương Thần Vực (Cửa Hàng)
    4152067, -- Tàu Lượn Kính Vạn Hoa (Cửa Hàng)
    4152068, -- Tàu Lượn Chúa Tể Gai Độc (Cửa Hàng)
    4152069, -- Tàu Lượn Tinh Vân Sấm Sét (Cửa Hàng)
    4152070, -- Tàu Lượn Kỵ Binh Thần Giáp (Cửa Hàng)
    4152076, -- Tàu Lượn Cửu Phong Thiên Tôn (Cửa Hàng)
    4152077, -- Tàu Lượn (Cửa Hàng)
    4152078, -- Tàu Lượn Hải Mã Sắt (Cửa Hàng)
    4152079, -- Tàu Lượn Đôi Cánh Thế Giới Ngầm (Cửa Hàng)
    4152080, -- Ván Trượt CYCLE 7 (Cửa Hàng)
    4152092, -- Tàu Lượn Lam Sư Tinh Hà (Cửa Hàng)
    4152093, -- Tàu Lượn Ngọc Lang Thiên Giới (Cửa Hàng)
    4152094, -- Ván Trượt CYCLE 8 (Cửa Hàng)
    4152095, -- Dù Lượn Đôi Cánh Anukhra
    4152096, -- Dù Lượn Đôi Cánh Pharaoh
    4152097, -- Tàu Lượn Siêu Thú Ghidorah
    4152098, -- Dù Lượn Thời Quang Khả Biến
    4152099, -- Dù Lượn Vương Quyền Hắc Ám
    4152116, -- Tàu Lượn Long Thánh (Sảnh Một Người)

    -- ==============================================================================
    -- 3. TRANG PHỤC (OUTFITS), X-SUIT & PHỤ KIỆN
    -- ==============================================================================
    -- [ X-SUIT ]
    1407895, -- X-Suit Quạ Huyết (7 Sao)
    1407856, -- X-Suit Phượng Hoàng (7 Sao)
    1405628, -- X-Suit Pharaoh Vàng (6 Sao)
    1406469, -- X-Suit Pharaoh Vàng (7 Sao)
    1405870, -- X-Suit Quạ Huyết (6 Sao)
    1407140, -- X-Suit Poseidon (7 Sao)
    1407142, -- X-Suit Silvanus (7 Sao)
    1407141, -- X-Suit Bão Tuyết (7 Sao)
    1407550, -- X-Suit Ánh Sáng Cầu Vồng (7 Sao)
    1406638, -- X-Suit Hề Bí Ẩn (6 Sao) [Đen]
    1406641, -- X-Suit Hề Bí Ẩn (6 Sao) [Trắng]
    1406872, -- X-Suit Chúa Tể Âm Ty (7 Sao)
    1406971, -- X-Suit Marmoris (7 Sao)
    1407103, -- X-Suit Fiore (7 Sao)
    1407219, -- X-Suit Ignis (7 Sao)
    1407366, -- X-Suit Galadria (7 Sao)
    1407512, -- X-Suit Anukhra (7 Sao)
    1407625, -- X-Suit Dravion (7 Sao) [Nam]
    1407667, -- X-Suit Dravion (7 Sao) [Nữ]

    -- [ OUTFITS ]
    1407870, -- Bộ Nữ Thần Không Gian
    1407871, -- Bộ Thám Tử Đa Vũ Trụ
    1407812, -- Bộ Vệ Binh Hoang Dã
    1407758, -- Bộ Tiên Nữ Mùa Đông
    1407286, -- Bộ Mèo Cyber Tinh Nghịch
    1407329, -- Bộ Ánh Sáng Tĩnh Lặng
    1407391, -- Bộ Nữ Bá Tước Ma Cà Rồng
    1407392, -- Bộ Kẻ Phá Hoại Man Rợ
    1407387, -- Bộ Tử Thần Tận Thế
    1407440, -- Bộ Kẻ Chinh Phục Bắc Cực
    1406985, -- Bộ Người Tình Bãi Biển
    1407470, -- Bộ Thiên Thần Nổi Loạn
    1407471, -- Bộ Cực Quang Nanh Ngọc
    1407522, -- Bộ Hậu Duệ Tiên Cát
    1407330, -- Bộ Đô Đốc Bóng Ma
    1407523, -- Bộ Uy Quyền Tà Ác
    1407558, -- Bộ Thái Dương Thăng Hoa
    1407559, -- Bộ Ánh Sáng Nguyệt Cung
    1407572, -- Bộ Huyết Dạ Hoàng Hôn
    1407682, -- Bộ Kén Ẩn Sĩ
    1407695, -- Bộ Lễ Tình Nhân Rùng Rợn
    1407696, -- Bộ Lăng Kính Thăng Hoa
    1407632, -- Bộ Hắc Dạ Tà Ác
    1407573, -- Bộ Bóng Ma Điện Tử
    1406398, -- Bộ Bóng Ma Rực Lửa
    1406399, -- Bộ Kỵ Binh Oai Vệ
    1406482, -- Bộ Chúa Tể Gai Góc
    1406483, -- Bộ Tinh Vân Sấm Sét
    1406555, -- Bộ Khuôn Mặt Địa Ngục
    1406573, -- Bộ Thiên Nga Bóng Ma
    1406574, -- Bộ Quan Tòa Vũ Trụ
    1406656, -- Bộ Trưa Đẫm Máu
    1406657, -- Bộ Đô Đốc Biển Sao
    1406742, -- Bộ Đạo Sư Bạc
    1406744, -- Bộ Hiệp Sĩ Thái Dương
    1406789, -- Bộ Bóng Ma Địa Ngục
    1406823, -- Bộ Giọt Nguyệt Bất Diệt
    1406824, -- Bộ Kẻ Thù Nhuốm Máu
    1406897, -- Bộ Ác Mộng Đỏ Thẫm
    1407277, -- Trang Phục Hỏa Thần Cổ Ngữ
    1406891, -- Trang Phục Linh Hồn Xác Ướp
    1405623, -- Bộ Xác Ướp Vàng
    1400687, -- Bộ Xác Ướp Trắng
    1407618, -- Bộ Thực Hồn Bắc Cực (Polar Spectrophage)

    -- [ Dragon Ball Super Collab ]
    1406937, -- Trang Phục Nhân Vật Super Saiyan Son Goku
    1406938, -- Trang Phục Nhân Vật Frieza
    1406939, -- Trang Phục Nhân Vật Son Goku
    1406947, -- Trang Phục Nhân Vật Vegeta
    1406948, -- Trang Phục Nhân Vật Super Saiyan Vegeta
    1406950, -- Trang Phục Beerus
    1406951, -- Trang Phục Ma Bư
    1406952, -- Trang Phục Quy Lão Kame
    1406953, -- Trang Phục Nhân Vật Gohan Siêu Cấp
    1406954, -- Trang Phục Nhân Vật Piccolo
    1407264, -- Trang Phục Nhân Vật Vegito
    1407265, -- Trang Phục Nhân Vật Vegito Siêu Saiyan
    1407266, -- Trang Phục Nhân Vật Vegito Siêu Saiyan Xanh
    1407267, -- Trang Phục Nhân Vật Son Goku Siêu Saiyan Xanh
    1407268, -- Trang Phục Nhân Vật Son Goku Siêu Saiyan Xanh (Bị Thương)
    1407269, -- Trang Phục Nhân Vật Vegeta Super Saiyan Xanh
    1407270, -- Trang Phục Nhân Vật Vegeta Siêu Saiyan Xanh (Bị Thương)
    1407271, -- Trang Phục Nhân Vật Bulma

    -- [ Evangelion Collab ]
    1406385, -- Plugsuit Evangelion Shinji
    1406386, -- Plugsuit Evangelion Rei
    1406387, -- Plugsuit Evangelion Asuka
    1406388, -- Plugsuit Evangelion Mari
    1406389, -- Plugsuit Evangelion Kaworu

    -- [ Attack on Titan Collab ]
    1407563, -- Trang Phục Nhân Vật Eren Jaeger
    1407565, -- Trang Phục Nhân Vật Mikasa Ackermann
    1407566, -- Trang Phục Nhân Vật Armin Arlelt
    1407567, -- Trang Phục Titan Khổng Lồ (Armin)
    1407568, -- Trang Phục Nhân Vật Levi
    1407569, -- Trang Phục Titan Bọc Thép

    -- [ Kaiju No. 8 Collab ]
    1407672, -- Trang Phục Nhân Vật Kafka Hibino
    1407673, -- Trang Phục Kaiju No. 8
    1407674, -- Trang Phục Nhân Vật Kikoru Shinomiya
    1407675, -- Trang Phục Kaiju No. 9
    1407676, -- Trang Phục Kaiju No. 10
    1407677, -- Trang Phục Nhân Vật Mina Ashiro
    1407678, -- Trang Phục Nhân Vật Reno Ichikawa
    1407679, -- Trang Phục Nhân Vật Soshiro Hoshina

    -- [ BlackPink & Kpop Collabs ]
    1406132, -- Trang phục DDU-DU DDU-DU ROSÉ
    1406133, -- Trang phục DDU-DU DDU-DU JENNIE
    1406134, -- Trang phục DDU-DU DDU-DU JISOO
    1406135, -- Trang phục DDU-DU DDU-DU LISA
    1406161, -- Trang phục How You Like That ROSÉ
    1406162, -- Trang phục How You Like That JENNIE
    1406163, -- Trang phục How You Like That JISOO 
    1406164, -- Trang phục How You Like That LISA
    1406178, -- Trang phục Lovesick Girls ROSÉ
    1406179, -- Trang phục Lovesick Girls JENNIE
    1406180, -- Trang phục Lovesick Girls JISOO
    1406181, -- Trang phục Lovesick Girls LISA
    1407346, -- PUBGM X NewJeans MINJI Set
    1407347, -- PUBGM X NewJeans HANNI Set
    1407348, -- PUBGM X NewJeans HAERIN Set
    1407349, -- PUBGM X NewJeans DANIELLE Set
    1407350, -- PUBGM X NewJeans HYEIN Set
    1407745, -- Trang Phục RAMI (Babymonster)
    1407746, -- Trang Phục ASA (Babymonster)
    1407747, -- Trang Phục AHYEON (Babymonster)
    1407748, -- Trang Phục RORA (Babymonster)
    1407749, -- Trang Phục CHIQUITA (Babymonster)
    1407750, -- Trang Phục PHARITA (Babymonster)
    1407751, -- Trang Phục RUKA (Babymonster)
    1407826, -- Trang Phục PUBG MOBILE × aespa KARINA
    1407827, -- Trang Phục PUBG MOBILE × aespa GISELLE
    1407828, -- Trang Phục PUBG MOBILE × aespa WINTER
    1407829, -- Trang Phục PUBG MOBILE × aespa NINGNING
    1407687, -- Trang Phục G-DRAGON PEACEMINUSONE
    1407688, -- Trang Phục Sân Khấu của G-DRAGON

    -- [ CÁC COLLAB NỔI BẬT KHÁC (Messi, Lý Tiểu Long, SPYxFAMILY...) ]
    1406648, -- Trang Phục Biểu Tượng Bóng Đá Messi
    1406649, -- Trang Phục Huyền Thoại Siêu Sao Messi
    1406728, -- Trang Phục Kung Fu Lý Tiểu Long
    1406729, -- Trang Phục Chuyên Gia Cận Chiến Lý Tiểu Long
    1406730, -- Trang Phục Rồng Gầm Lý Tiểu Long
    1406731, -- Trang Phục Võ Sĩ Lý Tiểu Long
    1407206, -- SPY×FAMILY Trang Phục Hoàng Hôn
    1407401, -- C.C. Set
    1407402, -- Kallen Kozuki Set
    1407404, -- Suzaku Kururugi Set
    1407405, -- ZERO Set
    1407408, -- Emperor Lelouch Set
    1407769, -- Okarun(transformed) Set
    1407770, -- Okarun Set
    1407771, -- Momo Set
    1407772, -- Jiji(transformed) Set
    1407773, -- Aira Set
    1407794, -- Trang Phục Nhân Vật John Shelby
    1407795, -- Trang Phục Nhân Vật Arthur Shelby
    1407796, -- Trang phục Thomas Shelby
    1407798, -- Trang Phục Nhân Vật Iori Yagami
    1407800, -- Trang Phục Nhân Vật Mai Shiranui
    1407801, -- Trang Phục Nhân Vật Nakoruru
    1407846, -- Trang Phục Nhân Vật Kimono Ryomen Sukuna
    1407848, -- Trang Phục Nhân Vật Suguru Geto
    1407901, -- Trang Phục Nhân Vật Isagi Yoichi
    1407902, -- Trang Phục Nhân Vật Bachira Meguru

    -- [ Set Đồ Đỏ Tự Nhiên & Siêu VIP của Game ]
    1405160, -- Huyền Thoại Godzilla
    1405161, -- Siêu Thú Ghidorah
    1405186, -- Bộ Đồ Godzilla
    1405662, -- Trang phục Giáp Samurai
    1405663, -- Trang phục Sát Thủ Bóng Đêm
    1406020, -- Trang phục Quái Thú
    1406398, -- Trang phục Hỏa Diệm Ma Giáp
    1406399, -- Trang phục Kỵ Binh Thần Giáp
    1406456, -- Trang Phục Anh Hùng Truyền Thuyết
    1406568, -- Trang Phục Nữ Hoàng Bóng Đêm
    1406569, -- Trang Phục Minh Vương Hành Quyết
    1406732, -- Trang Phục Nữ Đế Hoàng Kim
    1406733, -- Trang Phục Hoàng Đế Hoàng Kim
    1406764, -- Trang Phục Thiếu Nữ Đỏ Rực

    -- ==============================================================================
    -- 4. ÁO, QUẦN, GIÀY ĐẸP & TDM (PHONG CÁCH CỰC CHẤT)
    -- ==============================================================================
    -- [ BAPE & ALAN WALKER ]
    1400569, -- BAPE MIX CAMO HOODIE
    1400650, -- BAPE MIX CAMO SHORTS
    1400651, -- BAPE STA MID
    1404000, -- BAPE City Camo Hoodie
    1404002, -- BAPE City Camo Pants
    1404003, -- BAPE Sta Mid
    1404048, -- Áo BAPE X PUBGM CAMO
    1404049, -- Áo Hoodie cá mập BAPE X PUBGM CAMO
    1404050, -- Quần BAPE X PUBGM CAMO
    1404051, -- Giày BAPE X PUBGM CAMO
    1404016, -- Alan Walker T-shirt
    1404017, -- Alan Walker Hoodie
    1404042, -- Trang phục Alan Walker
    1404043, -- Áo Alan Walker
    1404044, -- Quần Alan Walker
    1404045, -- Giày Alan Walker
    1404340, -- Trang phục Alan Walker 2021
    1403038, -- Alan Walker Mask
    1403064, -- Khẩu trang Alan Walker

    -- [ Đồ TDM Phổ Biến (Khăn bịt mặt, Áo Lính, Áo Khoác Đen...) ]
    402001, -- Khăn rằn sinh tồn
    402037, -- Khăn quàng cao bồi
    402043, -- Khăn quàng PUBG (Đỏ-Đen)
    402045, -- Khăn quàng PUBG (Chiến thuật)
    1400158, -- Mặt Nạ Hockey
    1402005, -- Mysterious Leather Mask
    1403100, -- Mặt nạ người leo núi
    403010, -- Áo Ba Lỗ Bẩn (Trắng)
    403028, -- Áo Trench coat (Màu đen)
    403181, -- Áo lính sa mạc
    403182, -- Áo Hoodie săn mồi (Đen)
    403183, -- Áo Hoodie biệt kích (Trắng)
    403192, -- Áo khoác bomber
    404006, -- Quần Jeans (Nâu)
    404008, -- Quần lính (Ka-ki)
    404013, -- Quần lính (Rằn ri)
    404015, -- Quần Jeans Bó (Màu Lam)
    404026, -- Quần túi hộp (Màu be)
    404028, -- Quần túi hộp (Màu đen)
    404084, -- Quần thể thao ngắn (Đen)
    404100, -- Quần người ẩn nấp (Đen)
    405001, -- Giày đế mềm (Màu trắng)
    405002, -- Giày thể thao cổ cao
    405019, -- Giày lính chim ưng (Đen)
    405044, -- Giày đế mềm (Đen)
    1400013, -- Quần Jeans Mỹ

    -- [ CÁC ÁO LẺ VIP (Collab, Siêu Xe) ]
    1404142, -- Áo thun THE WALKING DEAD (Trắng)
    1404143, -- Áo thun THE WALKING DEAD (Đen)
    1404218, -- Áo Hoodie COVERNAT (Trắng)
    1404219, -- Áo Hoodie COVERNAT (Đen)
    1404326, -- Áo thun Xiaomi
    1404327, -- Áo thun OnePlus
    1404405, -- Áo Đấu Hợp Tác Messi × PUBG MOBILE
    1404406, -- Áo Thun Lý Tiểu Long
    1404411, -- Hoodie Ducati
    1404412, -- Giày Ducati Corse City C2
    1404413, -- Quần Ducati Sport C2
    1404414, -- Áo Khoác Ducati Speed Evo C2
    1404426, -- Áo PMGC 2023
    1404427, -- Quần Người Chinh Phục Pagani
    1404428, -- Giày Người Chinh Phục Pagani
    1404508, -- Áo Hoodie Mr.Beast
    1400324, -- áo b
    1400325, -- áo a
    452001, 452002, 452003, -- Găng Tay (Gloves)
    
        -- [ HÀNH ĐỘNG ]
    12201301, -- Hành động Sát thủ Gothic
    12216101, -- Hành động Võ sĩ Huyết Ưng
    12212201, -- Hành động Sát thủ Cực Ám
    12219207, -- Hành động Đại tướng Thiên Ngưu
    12209001, -- Hành động Võ sĩ (Samurai)
    12219561, -- Hành động Áo choàng Đỏ thẫm
    12210001, -- Hành động Cái chạm của Tử thần
    12219022, -- Hành động Thiết vệ Gai góc
    12208801, -- Hành động Dũng sĩ Bán thần
    12210801, -- Hành động Thợ săn Vỏ bạc
    12200701, -- Hành động Du hành Không thời gian
    12219242, -- Hành động Dạo bước Bầu trời
    12206001, -- Hành động Hoa linh Đồng xanh
    12205401, -- Hành động Vua của muôn thú
    12205201, -- Hành động Trái tim Cự thú
    12212601, -- Hành động Sát lục Thần bí
    12205601, -- Hành động Linh hồn Cự thú
    12219208, -- Hành động Hầu vương Cyber
    12212001, -- Hành động Võ thánh
    12206801, -- Hành động Hải long Thần bí
    12209801, -- Hành động Ngự linh sư
    12211401, -- Hành động Nữ phù thủy Băng tuyết
    12207001, -- Hành động Du hành Biển sao
    12211801, -- Hành động Chúa tể Trật tự
    12207901, -- Hành động Hải vương Quyến rũ
    12203401, -- Hành động Kỷ niệm Ảo ảnh
    12204001, -- Hành động Chú hề (Ngày Cá tháng Tư)
    12201801, -- Hành động Người bảo vệ Vùng tuyết
    12215601, -- Hành động Siêu nhân Hằng tinh
    12215532, -- Hành động Lãnh chúa Ngọn lửa
    12213201, -- Hành động Kế hoạch Ngày mai
    12215529, -- Hành động Kỵ sĩ Đua xe
    12219053, -- Hành động Nữ hoàng Trân bảo
    12204601, -- Hành động Thiên hạ Bố võ
    12215701, -- Hành động Hành tinh Vượn người
    12219003, -- Hành động Bóng tối Thần linh
    12219004, -- Hành động Ngân hồn Rực lửa
    12219009, -- Hành động Mê hoặc Rực lửa
    12219216, -- Hành động Tế tư Héo úa
    
    
    -- tóc mặt tùm lum
    1404198, 1410085, 1404366, 1403137, 1410480, 1403028, 1400158, 40605011, 1404323, 1406001, 1403002,

-- ==============================================================================
    -- MŨ GIÁP VIP (CHỈ LẤY CẤP 1 - GỌN GÀNG, DỄ ẨN NẤP)
    -- ==============================================================================
    1502001183, -- Godzilla Helmet (Lv. 1)
    1502001194, -- Mũ MECHAGODZILLA (Cấp 1)
    1502001093, -- Mũ Thẩm Phán Anubis (Cấp 1) - Pharaoh
    1502001305, -- Mũ Giáp Siêu Nhân Thép (Cấp 1)
    1502001320, -- Mũ Giáp Biểu Tượng Bóng Đá Messi (Cấp 1)
    1502001105, -- Mũ Tàng Hình (Cấp 1)
    1502001364, -- Mũ Giáp PMGC 2023 (Cấp 1)
    1502001373, -- Mũ Giáp LINE FRIENDS BROWN (Cấp 1)
    1502001402, -- APEACH Helmet (LV.1)
    1502001403, -- Bellygom Helmet (LV.1)
    1502001427, -- Opanchu Helmet (Lv.1)
    1502001443, -- Mũ Giáp Sóng Âm Cuồng Loạn (Cấp 1)
    1502001450, -- Mũ Giáp Cún Tinh Nghịch (Cấp 1)
    1502001471, -- Turbo Granny (Beckoning cat) Helmet (Lv. 1)
    1502001480, -- Mũ Giáp PUBG MOBILE × aespa (Cấp 1)
    1502001490, -- Nakiri Ayame Helmet (Lv.1)
    1502001495, -- Mũ BLUE LOCK (Cấp 1)
    1502001001, -- Mũ pizza nóng (Cấp 1)
    1502001004, -- Mũ Cyberpunk (Tím) (Cấp 1)
    1502001005, -- Mũ hộp sọ (Cấp 1)
    1502001046, -- Mũ Samurai - danh dự (Cấp 1)
    1502001058, -- Mũ bảo hiểm Monarch (Cấp 1)
    1502001064, -- Mũ bảo hiểm Thiên Sứ (Cấp 1)
    1502001073, -- Mũ Vệ Binh Robot (Cấp 1)
    1502001078, -- Mũ Ninja Sát Thủ (Cấp 1)
    1502001086, -- Mũ Chuột Tinh Nghịch (Cấp 1)
    1502001099, -- Mũ Corgi (Cấp 1)
    1502001115, -- Mũ Bọ Rùa (Cấp 1)
    1502001133, -- Mũ Bí Ngô Kinh Dị (Cấp 1)
    1502001145, -- Mũ Chú Lính Chì (Cấp 1)
    1502001154, -- Mũ Giáp Đại Bàng Tỏa Sáng (Cấp 1)
    1502001175, -- Mũ Vịt Vàng B.Duck (Cấp 1)
    1502001230, -- Mũ Rồng Công Nghệ (Cấp 1)
    1502001248, -- Mũ Người Mở Đường (Cấp 1)
    1502001264, -- Mũ Ét Ô Ét (Cấp 1)
    1502001276, -- Mũ Vũ Công Bí Ẩn (Cấp 1)
    1502001294, -- Mũ Giáp Ma Pháp Sư (Cấp 1)
    1502001301, -- Mũ Giáp Archon Lừng Lẫy (Cấp 1)
    1502001357, -- Mũ Giáp Son Goku (Cấp 1)
    1502001381, -- Mũ Giáp Hỏa Linh Chí Tôn (Cấp 1)
    1502001416, -- Mũ Giáp PMGC 2024 (Cấp 1)
    1502001453, -- 2025 Esports Helmet (Lv. 1)

    -- ==============================================================================
    -- BA LÔ VIP (CHỈ LẤY CẤP 1 - GỌN GÀNG, DỄ ẨN NẤP)
    -- ==============================================================================
    1501001174, -- Ba lô Pharaoh (Cấp 1)
    1501001220, -- Ba lô Huyết Nha (Cấp 1)
    1501001265, -- Ba lô Poseidon (Cấp 1)
    1501001548, -- Balo Thần Thoại Viễn Cổ (Cấp 1)
    1501001559, -- Balo Thanh Hoa Xà (Cấp 1)
    1501001567, -- Ba Lô Hỏa Linh Chí Tôn (Cấp 1)
    1501001577, -- Balo Đôi Cánh Vệ Thần (Cấp 1)
    1501001607, -- Balo Dơi Bóng Đêm (Cấp 1)
    1501001061, -- Ba lô Godzilla (Cấp 1)
    1501001062, -- Ba Lô Siêu Thú Ghidorah (Cấp 1)
    1501001082, -- Ba lô Genbu (Cấp 1)
    1501001112, -- Ba lô Pig Ngốc Nghếch (Cấp 1)
    1501001133, -- Ba lô Joker Khát Máu (Cấp 1)
    1501001243, -- Ba Lô Vịt Vàng B.Duck (Cấp 1)
    1501001273, -- Ba lô MECHAGODZILLA (Cấp 1)
    1501001304, -- Ba lô Ma Vương (Cấp 1)
    1501001331, -- Ba lô của Jinx (Cấp 1)
    1501001340, -- Ba Lô Hải Cẩu Tuyết (Cấp 1)
    1501001376, -- Ba lô Máy Hát Cổ Điển (Cấp 1)
    1501001400, -- Ba lô Baby Shark (Cấp 1)
    1501001463, -- Ba Lô BoBoiBoy (Cấp 1)
    1501001476, -- Ba Lô Biểu Tượng Bóng Đá Messi (Cấp 1)
    1501001480, -- Ba Lô Mì Indomie (Cấp 1)
    1501001487, -- Ba Lô Con Mắt Chết Chóc (Cấp 1)
    1501001521, -- Ba Lô Quy Lão Kame (Cấp 1)
    1501001539, -- Ba Lô PMGC 2023 (Cấp 1)
    1501001540, -- Ba Lô Gà Rán KFC (Cấp 1)
    1501001554, -- Ba Lô LINE FRIENDS SALLY (Cấp 1)
    1501001587, -- Ba Lô Đại Úy Loạn Thế (Cấp 1)
    1501001597, -- Bellygom Backpack (LV.1)
    1501001632, -- Opanchu Backpack (Lv.1)
    1501001643, -- Frieren&Mimic Backbag (Lv.1)
    1501001650, -- Ba Lô Titan Khổng Lồ Cấp 1
    1501001683, -- Ba Lô Balenciaga (Cấp 1)
    1501001715, -- SAKAMOTO TARO Backpack (Lv.1)
    1501001720, -- Ba Lô BLUE LOCK (Cấp 1)
    
        -- [ BALO, MŨ & DÙ LƯỢN ]
    1501001024, -- Balo Bá Tước
    1502001014, -- Mũ Đinh
    1502001439, -- mũ vương miện
    1502001069, -- mũ cương thi
    1502001023, -- mũ băng
    

    
    -- id bổ xung
    1400092, 1400101, 1400122, --tư lệnh
    1404191, -- quần bộ hành
    1405128, 1405129, 140224445, 140224445, -- crew
    1407961, 1407962, 1407963, 1407964, 1407965, 1407966, 1407967, 1407968, 1407969, 1407970, 1407971, 1502001508, 1502002508, 1502003508, 1411134, 1411133, 1411135, 1403771, 1403770, 1407994, 1407993, 1101006106, 1101006098, 4151145, 1903230, 1903231, 1903232, 1908117, 1908118, 1908119, 19116002, 19116003, 19116004, 1961070, 1961071, 1961072, 1961073, 1408045, 1408038, 1407990,1407922, -- Trang Phục Nữ Thần Ái Tình
    1407704, -- Trang Phục Cô Dâu Tinh Quái
    1400782, -- Trang phục băng tuyết
    1407614, -- Trang Phục Optimus Prime Transformers
    1407276, -- Trang Phục Vệ Thần Tình Ái
    1410356, -- Mặt Nạ Ma Vương Huyết Hồn
    40605012, -- Tóc Hai Chùm
    401035, -- Mũ cao bồi (Trắng)
}

_G.INS_BASE = 2000000000
_G.PKG_SLOT = 3
_G.MELEE_ID = 108
_G.HAT_SUB = 401
_G.MASK_SUB = 402
local OUTFIT_SUB = 403
local PANTS_SUB = 404
local SHOES_SUB = 405
local GLASS_SUB = 407
local GLIDER_SUB = 415      
local GLOVES_SUB = 452
local GLIDER_SUBS = { [413] = true, [414] = true, [415] = true }

F.CUST_SLOT = {
    NONE = 0,
    HeadEquipemtSlot = 1,
    HairEquipemtSlot = 2,
    HatEquipemtSlot = 3,
    FaceEquipemtSlot = 4,
    ClothesEquipemtSlot = 5,
    PantsEquipemtSlot = 6,
    ShoesEquipemtSlot = 7,
    BackpackEquipemtSlot = 8,
    HelmetEquipemtSlot = 9,
    ArmorEquipemtSlot = 10,
    ParachuteEquipemtSlot = 11,
    GlassEquipemtSlot = 12,
    NightVisionEquipemtSlot = 13,
    BeardEquipemtSlot = 14,
    GlideEquipemtSlot = 15,
    HandEffectEquipemtSlot = 16,
    BackPack_PendantSlot = 17,
}
_G.CustSlotType = F.CUST_SLOT

local CHASSIS_LIGHT_SUB = 7302
local CHASSIS_LIGHT_IDS = { [7302001] = true, [7302002] = true }
local DEFAULT_CHASSIS_LIGHT = 7302002
local PARACHUTE_SUB = 701   
local DEFAULT_PARACHUTE_RES = 703001  
local TAB_SUIT = 10
local TAB_CLOTHES = 3
local PAGE_AVATAR = 1
local PAGE_VEHICLE = 6
local PAGE_PARACHUTE = 5
local HALL_THEME_TYPE = 202
local SUBTYPE_DEFAULT_TAB = {
    [401] = 1, [402] = 2, [403] = 10, [404] = 4, [405] = 5, [407] = 14,
    [501] = 15, [504] = 15, [502] = 16, [505] = 16,
}
local HAT_SUBS = { [401] = true }
local HELMET_SUBS = { [502] = true, [505] = true }
local HEAD_SUBS = { [401] = true } -- [FIX VIP] Đã xóa 502 và 505 để tách biệt hoàn toàn Mũ Bảo Hiểm khỏi Tóc/Mũ Thời Trang
local BAG_SUBS = { [501] = true, [504] = true }
local FACE_SUBS = { [402] = true, [407] = true }
local BODY_SUBS = { [404] = true, [405] = true, [501] = true, [504] = true, [502] = true, [505] = true }
local GUN_SUB = { [101]=true, [102]=true, [103]=true, [104]=true, [105]=true, [106]=true, [107]=true }
local NET_OK = NetErrorCode_NONE or "ok"

local R = { insToRes = {}, resToIns = {}, byWeapon = {} }
local _matchApplied = false

_G.AddOutfitPersist = _G.AddOutfitPersist or { path = nil, dirty = false, scheduled = false, loaded = nil, lastWritten = nil, configVehicleSlots = nil, configWeapons = nil, configSlots = nil, lobbyVehicleSubType = nil, lobbyVehicleIns = nil, lobbyVehicleResID = nil, hallThemeResID = nil, hallThemeIns = nil, configChassisLight = nil, configChassisLightMap = nil }
local PERSIST = _G.AddOutfitPersist

F.persistMarkDirty = function() end

local PERF = {
    lobbySynced     = false,
    mappingsDirty   = true,
    desiredSkins    = nil,
    skinTarget      = {},
    matchActive     = false,
    lastBootstrapAt = 0,
    wearDoneThisMatch = false,  
}
local MATCH_TICK_SEC    = 3.0
local MATCH_MAX_SEC     = 45.0
local BOOTSTRAP_COOLDOWN = 2.0
local INJECT_RETRY_MAX  = 5
local INJECT_RETRY_SEC  = 3.0

function F.lobbyState()
    _G.AddOutfitLobbyState = _G.AddOutfitLobbyState or {
        wardrobeRefreshed = false,
        reapplyScheduled  = false,
        reapplyDone       = false,
        outfitResolved    = false,
        skinResolved      = false,
        cachedOutfit      = nil,
        cachedSkin        = nil,
        injectRefreshGen  = 0,
        lobbySynced       = false,
    }
    return _G.AddOutfitLobbyState
end

local LOBBY = setmetatable({}, {
    __index = function(_, k) return F.lobbyState()[k] end,
    __newindex = function(_, k, v) F.lobbyState()[k] = v end,
})

function F.invalidateLobbyResolved()
    LOBBY.outfitResolved = false
    LOBBY.skinResolved   = false
    LOBBY.cachedOutfit   = nil
    LOBBY.cachedSkin     = nil
end

function F.perfInvalidateLobby()
    LOBBY.lobbySynced   = false
    PERF.mappingsDirty = true
    PERF.desiredSkins  = nil
    for k in pairs(PERF.skinTarget) do PERF.skinTarget[k] = nil end
    F.invalidateLobbyResolved()
end

function F.cache()
    _G.AddOutfitEquippedCache = _G.AddOutfitEquippedCache or {
        outfitRes = nil, outfitIns = nil,
        hatRes = nil, hatIns = nil,
        maskRes = nil, maskIns = nil,
        glassRes = nil, glassIns = nil,
        tshirtRes = nil, tshirtIns = nil,
        pantsRes = nil, pantsIns = nil,
        shoesRes = nil, shoesIns = nil,
        bagRes = nil, bagIns = nil,
        helmetRes = nil, helmetIns = nil,
        weapons = {},
        vehicleSlots = {},  
        hallThemeRes = nil, hallThemeIns = nil,
        parachuteRes = nil, parachuteIns = nil,
        gliderRes = nil, gliderIns = nil,
        glovesRes = nil, glovesIns = nil,
    }
    return _G.AddOutfitEquippedCache
end

function F.cfg(resID)
    if not resID or not CDataTable or not CDataTable.GetTableData then return nil end
    return CDataTable.GetTableData("Item", resID)
end

function F.subType(c)
    return c and (c.ItemSubType or c.itemSubType) or nil
end

function F.wardrobeTab(resID)
    local c = F.cfg(resID)
    return c and tonumber(c.WardrobeTab) or 0
end

function F.depotResID(v)
    return v and tonumber(v.resID or v.res_id) or nil
end

function F.resToCustSlot(resID, st)
    resID, st = tonumber(resID), tonumber(st)
    if not resID or resID <= 0 then return nil end
    st = st or F.subType(F.cfg(resID))
    if st == HAT_SUB or HAT_SUBS[st] then return F.CUST_SLOT.HatEquipemtSlot end
    if st == OUTFIT_SUB then return F.CUST_SLOT.ClothesEquipemtSlot end
    if st == PANTS_SUB then return F.CUST_SLOT.PantsEquipemtSlot end
    if st == SHOES_SUB then return F.CUST_SLOT.ShoesEquipemtSlot end
    if st == MASK_SUB then return F.CUST_SLOT.FaceEquipemtSlot end
    if st == GLASS_SUB then return F.CUST_SLOT.GlassEquipemtSlot end
    if st == GLOVES_SUB then return F.CUST_SLOT.HandEffectEquipemtSlot end
    if BAG_SUBS[st] then return F.CUST_SLOT.BackpackEquipemtSlot end
    if HELMET_SUBS[st] then return F.CUST_SLOT.HelmetEquipemtSlot end
    if F.isParachuteRes(resID) or st == PARACHUTE_SUB then return F.CUST_SLOT.ParachuteEquipemtSlot end
    if F.isGlideRes(resID) or GLIDER_SUBS[st] then return F.CUST_SLOT.GlideEquipemtSlot end
    return nil
end

function F.isSuitRes(resID)
    if F.subType(F.cfg(resID)) ~= OUTFIT_SUB then return false end
    return F.wardrobeTab(resID) ~= TAB_CLOTHES
end

function F.isTshirtRes(resID)
    return F.subType(F.cfg(resID)) == OUTFIT_SUB and F.wardrobeTab(resID) == TAB_CLOTHES
end

function F.weaponIdFromSkin(resID)
    local m = CDataTable and CDataTable.GetTableData and CDataTable.GetTableData("WeaponSkinMapping", resID)
    if not m then return nil end
    return m.WeaponID or m.WeaponId
end

function F.isValidWeaponId(weaponID)
    weaponID = tonumber(weaponID)
    if not weaponID or weaponID <= 0 then return false end
    if weaponID == MELEE_ID then return true end
    return weaponID >= 101000 and weaponID < 108000
end

function F.isValidWeaponPersistEntry(weaponID, resID)
    weaponID, resID = tonumber(weaponID), tonumber(resID)
    if not F.isValidWeaponId(weaponID) or not resID or resID <= 0 then return false end
    if weaponID == resID then return false end
    if resID >= 1800000 and resID < 1810000 then return false end
    if resID >= 1900000 and resID < 2000000 then return false end
    if F.isInjectedRes(resID) then
        local wid = tonumber(F.weaponIdFromSkin(resID))
        return wid and wid == weaponID
    end
    local wid = tonumber(F.weaponIdFromSkin(resID))
    return wid and wid == weaponID
end

function F.sanitizeConfigWeapons(wmap)
    if type(wmap) ~= "table" then return {} end
    local clean = {}
    for wid, res in pairs(wmap) do
        wid, res = tonumber(wid), tonumber(res)
        if F.isValidWeaponPersistEntry(wid, res) then clean[wid] = res end
    end
    return clean
end

function F.indexWeaponSkin(resID, insID)
    resID, insID = tonumber(resID), tonumber(insID)
    if not resID or not insID then return end
    local c = F.cfg(resID)
    local st = F.subType(c)
    if not (GUN_SUB[st] or st == MELEE_ID) then return end
    local wid = F.weaponIdFromSkin(resID)
    wid = tonumber(wid)
    if not wid or wid <= 0 then return end
    R.byWeapon[wid] = R.byWeapon[wid] or {}
    R.byWeapon[wid][resID] = insID
end

function F.isInjectedIns(ins)
    return ins and R.insToRes[tonumber(ins)] ~= nil
end

function F.isInjectedRes(res)
    return res and R.resToIns[tonumber(res)] ~= nil
end

function F.isWeaponSkinRes(resID)
    resID = tonumber(resID)
    if not resID then return false end
    local st = F.subType(F.cfg(resID))
    return GUN_SUB[st] or st == MELEE_ID
end

function F.isWeaponSkinIns(insID)
    insID = tonumber(insID)
    if not insID then return false end
    local res = R.insToRes[insID]
    return res and F.isWeaponSkinRes(res)
end

function F.cleanArmoryPollution()
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        if not Arm.rsp_list then return end
        if Arm.rsp_list.install_list then
            for wid, entry in pairs(Arm.rsp_list.install_list) do
                local ins = tonumber(entry and entry.skin_id)
                if ins and not F.isWeaponSkinIns(ins) then
                    Arm.rsp_list.install_list[wid] = nil
                end
            end
        end
        if Arm.rsp_list.skin_list then
            for wid, skins in pairs(Arm.rsp_list.skin_list) do
                if type(skins) == "table" then
                    for resID in pairs(skins) do
                        if not F.isWeaponSkinRes(tonumber(resID)) then
                            skins[resID] = nil
                        end
                    end
                end
            end
        end
    end)
end

function F.depotSubType(insID, resID)
    resID = tonumber(resID) or tonumber(R.insToRes[insID])
    local st = F.subType(F.cfg(resID))
    if st then return st end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    return d and tonumber(d.itemSubType)
end

function F.tryLocalWearByIns(insID)
    insID = tonumber(insID)
    if not insID then return false end
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return false end -- Bỏ qua nếu tắt Mod Skin
    if not (DataMgr and DataMgr._AddOutfitExpireHooked) then pcall(F.hookNotice) end
    local resID = R.insToRes[insID]
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not resID and d then resID = tonumber(d.resID or d.res_id) end
    if not resID or resID <= 0 then return false end
    local st = F.depotSubType(insID, resID)

    local function mapLocal()
        if not R.insToRes[insID] then
            R.insToRes[insID] = resID
            R.resToIns[resID] = insID
        end
    end

    if st == GLOVES_SUB then mapLocal(); F.putOnGloves(insID) return true end
    F.clearItemExpire(d, insID, resID)
    F.ensureDepotItemValid(insID, resID)
    if F.isParachuteRes(resID) then mapLocal(); return F.putOnParachute(insID) end
    if F.isGlideRes(resID) or GLIDER_SUBS[st] then mapLocal(); return F.putOnGlider(insID) end

    if st == OUTFIT_SUB then
        mapLocal()
        if F.isSuitRes(resID) or F.wardrobeTab(resID) == TAB_SUIT then
            F.putOnOutfit(insID)
        else
            F.putOnRoleWear(insID)
        end
        return true
    end
    if st == HAT_SUB or HEAD_SUBS[st] then mapLocal(); F.putOnHat(insID) return true end
    if FACE_SUBS[st] then mapLocal(); F.putOnFaceAccessory(insID) return true end
    if BODY_SUBS[st] or HELMET_SUBS[st] then mapLocal(); F.putOnRoleWear(insID) return true end

    if not F.isInjectedIns(insID) then return false end
    if GUN_SUB[st] then
        local wid = F.weaponIdFromSkin(resID)
        if wid then F.equipWeaponSkin(wid, insID) end
        return true
    end
    if st == MELEE_ID then F.equipWeaponSkin(MELEE_ID, insID) return true end
    if F.isHallThemeRes(resID) and (F.isInjectedIns(insID) or F.isInjectedRes(resID)) then
        mapLocal()
        return F.putOnHallTheme(insID)
    end
    if F.isVehicleRes(resID) and (F.isInjectedIns(insID) or F.isInjectedRes(resID)) then
        mapLocal()
        return F.putOnVehicle(insID)
    end
    return false
end

function F.isHallThemeRes(resID)
    local c = F.cfg(tonumber(resID))
    if not c then return false end
    local t = c.ItemType or c.itemType
    return t == HALL_THEME_TYPE
end

function F.isResourcesReady(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return false end
    if not F.isInjectedRes(resID) then return true end
    local ready = false
    pcall(function()
        local PufferConst = require("client.slua.logic.download.puffer_const")
        local mgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.puffer_odpak_manager)
        if mgr and mgr.GetStateByItemID then
            local st = mgr:GetStateByItemID(resID)
            ready = st == PufferConst.ENUM_DownloadState.Done
        end
    end)
    return ready
end

function F.requestResourceDownload(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 or not F.isInjectedRes(resID) then return end
    if F.isResourcesReady(resID) then return end
    _G.AddOutfitDownloadQueued = _G.AddOutfitDownloadQueued or {}
    if _G.AddOutfitDownloadQueued[resID] then return end
    _G.AddOutfitDownloadQueued[resID] = true
    pcall(function()
        local PM = require("client.slua.logic.download.puffer.puffer_manager")
        local PufferConst = require("client.slua.logic.download.puffer_const")
        PM.Download(PufferConst.ENUM_DownloadType.ODPAK, { resID }, "AddOutfit", function()
            _G.AddOutfitDownloadQueued[resID] = nil
        end)
    end)
end

function F.ensureInjectedResources()
    for res in pairs(R.resToIns) do
        F.requestResourceDownload(tonumber(res))
    end
end

function F.restorePufferHooks()
    pcall(function()
        local mgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.puffer_odpak_manager)
        if mgr and _G.AddOutfitPufferOrig then
            mgr.GetStateByItemID = _G.AddOutfitPufferOrig
        end
    end)
    pcall(function()
        local PM = require("client.slua.logic.download.puffer.puffer_manager")
        if PM and _G.AddOutfitPufferGetStateOrig then
            PM.GetState = _G.AddOutfitPufferGetStateOrig
        end
    end)
    pcall(function()
        local VAC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleAvatarComponent")
        local vacImpl = VAC and VAC.__inner_impl
        if vacImpl and _G.AddOutfitVehOrigAssets then
            vacImpl.LuaIsAssetsAlreadyAvailable = _G.AddOutfitVehOrigAssets
        end
    end)
end

function F.invalidateSocialWearCache()
    local s = _G.AddOutfitSocialState
    if s then
        s.wearPatchKey, s.snapshotKey, s.fullSnapshot, s.lastHandSkin = nil, nil, nil, nil
    end
end

function F.clearWeaponEquippedMark(weaponID)
    _G.AddOutfitWeaponEquipped = _G.AddOutfitWeaponEquipped or {}
    if weaponID then
        _G.AddOutfitWeaponEquipped[tonumber(weaponID)] = nil
    else
        for k in pairs(_G.AddOutfitWeaponEquipped) do _G.AddOutfitWeaponEquipped[k] = nil end
    end
end

function F.isWeaponVisuallyEquipped(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID then return false end
    return _G.AddOutfitWeaponEquipped and _G.AddOutfitWeaponEquipped[weaponID] == insID
end

function F.saveWeaponToCache(weaponID, resID, insID)
    F.clearWeaponEquippedMark(weaponID)
    weaponID, resID, insID = tonumber(weaponID), tonumber(resID), tonumber(insID)
    if not F.isValidWeaponPersistEntry(weaponID, resID) then return end
    local cch = F.cache()
    cch.weapons[weaponID] = { resID = resID, insID = insID or 0 }
    PERSIST.configWeapons = PERSIST.configWeapons or {}
    PERSIST.configWeapons[weaponID] = resID
    _G.AddOutfitLastAppliedSkin = {}
    _matchApplied = false
    F.perfInvalidateLobby()
    F.invalidateSocialWearCache()
    F.persistMarkDirty()
    F.log("Кэш скинов", weaponID, "→", resID)
end

function F.cacheWeaponSkinFromIns(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID or insID <= 0 then return end
    if F.isInjectedIns(insID) then
        F.saveWeaponToCache(weaponID, R.insToRes[insID], insID)
        return
    end
    pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        if d and d.resID and tonumber(d.resID) > 0 then
            F.saveWeaponToCache(weaponID, tonumber(d.resID), insID)
        end
    end)
end

function F.saveEquip(resID, insID)
    resID, insID = tonumber(resID), tonumber(insID)
    if not resID or not insID then return end
    local c = F.cfg(resID)
    local st = F.subType(c)
    local cch = F.cache()
    if st == OUTFIT_SUB then
        if F.wardrobeTab(resID) == TAB_CLOTHES then
            cch.tshirtRes, cch.tshirtIns = resID, insID
            _G.AddOutfitLastLobbyTshirtRes = resID
            F.persistRememberSlot("tshirt", resID)
        else
            cch.outfitRes, cch.outfitIns = resID, insID
            _G.AddOutfitLastLobbyOutfitRes = resID
            F.persistRememberSlot("outfit", resID)
            F.invalidateSocialWearCache()
        end
    elseif st == HAT_SUB then
        cch.hatRes, cch.hatIns = resID, insID
        _G.AddOutfitLastLobbyHatRes = resID
        F.persistRememberSlot("hat", resID)
    elseif st == MASK_SUB then
        cch.maskRes, cch.maskIns = resID, insID
        _G.AddOutfitLastLobbyMaskRes = resID
        F.persistRememberSlot("mask", resID)
    elseif st == GLASS_SUB then
        cch.glassRes, cch.glassIns = resID, insID
        _G.AddOutfitLastLobbyGlassRes = resID
        F.persistRememberSlot("glass", resID)
    elseif st == PANTS_SUB then
        cch.pantsRes, cch.pantsIns = resID, insID
        _G.AddOutfitLastLobbyPantsRes = resID
        F.persistRememberSlot("pants", resID)
    elseif st == SHOES_SUB then
        cch.shoesRes, cch.shoesIns = resID, insID
        _G.AddOutfitLastLobbyShoesRes = resID
        F.persistRememberSlot("shoes", resID)
    elseif BAG_SUBS[st] then
        cch.bagRes, cch.bagIns = resID, insID
        _G.AddOutfitLastLobbyBagRes = resID
        F.persistRememberSlot("bag", resID)
    elseif HELMET_SUBS[st] then
        cch.helmetRes, cch.helmetIns = resID, insID
        _G.AddOutfitLastLobbyHelmetRes = resID
        F.persistRememberSlot("helmet", resID)
    elseif st == PARACHUTE_SUB then
        cch.parachuteRes, cch.parachuteIns = resID, insID
        _G.AddOutfitLastLobbyParachuteRes = resID
        F.persistRememberSlot("parachute", resID)
    elseif F.isGlideRes(resID) then
        cch.gliderRes, cch.gliderIns = resID, insID
        _G.AddOutfitLastLobbyGliderRes = resID
        F.persistRememberSlot("glider", resID)
    elseif st == GLOVES_SUB then
        cch.glovesRes, cch.glovesIns = resID, insID
        _G.AddOutfitLastLobbyGlovesRes = resID
        F.persistRememberSlot("gloves", resID)
    elseif GUN_SUB[st] then
        local wid = F.weaponIdFromSkin(resID)
        if wid then F.saveWeaponToCache(wid, resID, insID) end
    elseif st == MELEE_ID then
        F.saveWeaponToCache(MELEE_ID, resID, insID)
    end
    _matchApplied = false
    F.perfInvalidateLobby()
    F.persistMarkDirty()
end

function F.findWornInsBySubType(st, filterFn)
    st = tonumber(st)
    if not st then return nil end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local AvatarData = require("client.logic.data.AvatarData")
    for _, ins in pairs(AvatarData.GetRoleWear()) do
        ins = tonumber(ins)
        if ins and ins > 0 then
            local d = wd:GetHallDepotItemDataByInsID(ins)
            if d and tonumber(d.itemSubType) == st then
                local res = tonumber(d.resID)
                if not filterFn or filterFn(res, d) then
                    return ins, res
                end
            end
        end
    end
    return nil
end

function F.syncHatCacheFromLobby()
    local cch = F.cache()
    pcall(function()
        local ins, res = F.findWornInsBySubType(HAT_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.hatRes, cch.hatIns = tonumber(res), ins
            return
        end
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        local headIns = tonumber(bag and bag.head_show) or 0
        if headIns <= 0 then return end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(headIns) or wd:GetHallDepotItemDataByInsID(headIns)
        if not d or not d.resID or tonumber(d.resID) <= 0 then return end
        local st = tonumber(d.itemSubType or F.subType(F.cfg(d.resID)))
        if HEAD_SUBS[st] then
            cch.hatRes, cch.hatIns = tonumber(d.resID), headIns
        end
    end)
end

function F.syncFaceCacheFromLobby()
    local cch = F.cache()
    pcall(function()
        local ins, res = F.findWornInsBySubType(MASK_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.maskRes, cch.maskIns = tonumber(res), ins
            _G.AddOutfitLastLobbyMaskRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(GLASS_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.glassRes, cch.glassIns = tonumber(res), ins
            _G.AddOutfitLastLobbyGlassRes = tonumber(res)
        end
    end)
end

function F.syncBodyCacheFromLobby()
    local cch = F.cache()
    pcall(function()
        local ins, res = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.wardrobeTab(r) == TAB_CLOTHES end)
        if ins and res and tonumber(res) > 0 then
            cch.tshirtRes, cch.tshirtIns = tonumber(res), ins
            _G.AddOutfitLastLobbyTshirtRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(PANTS_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.pantsRes, cch.pantsIns = tonumber(res), ins
            _G.AddOutfitLastLobbyPantsRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(SHOES_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.shoesRes, cch.shoesIns = tonumber(res), ins
            _G.AddOutfitLastLobbyShoesRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(GLOVES_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.glovesRes, cch.glovesIns = tonumber(res), ins
            _G.AddOutfitLastLobbyGlovesRes = tonumber(res)
        end
    end)
    pcall(function()
        for st in pairs(BAG_SUBS) do
            local ins, res = F.findWornInsBySubType(st)
            if ins and res and tonumber(res) > 0 then
                cch.bagRes, cch.bagIns = tonumber(res), ins
                _G.AddOutfitLastLobbyBagRes = tonumber(res)
                break
            end
        end
    end)
    pcall(function()
        for st in pairs(HELMET_SUBS) do
            local ins, res = F.findWornInsBySubType(st)
            if ins and res and tonumber(res) > 0 then
                cch.helmetRes, cch.helmetIns = tonumber(res), ins
                _G.AddOutfitLastLobbyHelmetRes = tonumber(res)
                break
            end
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.isSuitRes(r) end)
        if ins and res and tonumber(res) > 0 then
            cch.outfitRes, cch.outfitIns = tonumber(res), ins
            _G.AddOutfitLastLobbyOutfitRes = tonumber(res)
        end
    end)
end

function F.syncAirborneCacheFromLobby(saveToConfig)
    local cch = F.cache()
    local cfgPara = tonumber(PERSIST.configSlots and PERSIST.configSlots.parachute)
    local cfgGlide = tonumber(PERSIST.configSlots and PERSIST.configSlots.glider)
    local changed = false

    local function maybeSave(slotName, res)
        if not saveToConfig or not res or res <= 0 then return end
        if slotName == "parachute" and res == DEFAULT_PARACHUTE_RES
            and cfgPara and cfgPara > 0 and cfgPara ~= DEFAULT_PARACHUTE_RES then
            return
        end
        F.persistRememberSlot(slotName, res)
        changed = true
    end

    local function applyPara(res, ins)
        res, ins = tonumber(res), tonumber(ins)
        if not res or not ins or not F.isParachuteRes(res) then return end
        if cfgPara and cfgPara > 0 and not saveToConfig then
            if res == cfgPara then cch.parachuteIns = ins end
            return
        end
        if res == DEFAULT_PARACHUTE_RES and not saveToConfig then return end
        if cch.parachuteRes ~= res or cch.parachuteIns ~= ins then
            cch.parachuteRes, cch.parachuteIns = res, ins
            _G.AddOutfitLastLobbyParachuteRes = res
            maybeSave("parachute", res)
        end
    end

    local function applyGlide(res, ins)
        res, ins = tonumber(res), tonumber(ins)
        if not res or not ins or not F.isGlideRes(res) then return end
        if cfgGlide and cfgGlide > 0 and not saveToConfig then
            if res == cfgGlide then cch.gliderIns = ins end
            return
        end
        if cch.gliderRes ~= res or cch.gliderIns ~= ins then
            cch.gliderRes, cch.gliderIns = res, ins
            _G.AddOutfitLastLobbyGliderRes = res
            maybeSave("glider", res)
        end
    end

    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local paraIns = tonumber(fbd.GetParachute and fbd:GetParachute()) or 0
        if paraIns > 0 then
            local d = wd:GetValidHallDepotItemDataByInsID(paraIns) or wd:GetHallDepotItemDataByInsID(paraIns)
            applyPara(d and tonumber(d.resID), paraIns)
        end
        local glideIns = tonumber(fbd.GetAircraftOrGliding and fbd:GetAircraftOrGliding()) or 0
        if glideIns > 0 then
            local d = wd:GetValidHallDepotItemDataByInsID(glideIns) or wd:GetHallDepotItemDataByInsID(glideIns)
            applyGlide(d and tonumber(d.resID), glideIns)
        end
    end)
    pcall(function()
        for st in pairs(GLIDER_SUBS) do
            local ins, res = F.findWornInsBySubType(st)
            if ins and res then applyGlide(res, ins) break end
        end
        local ins, res = F.findWornInsBySubType(PARACHUTE_SUB)
        if ins and res then applyPara(res, ins) end
    end)
    if changed then F.persistMarkDirty() end
end

function F.syncWeaponCacheFromLobby(force)
    if LOBBY.lobbySynced and not force then return end
    LOBBY.lobbySynced = true
    PERF.mappingsDirty = true
    PERF.desiredSkins = nil
    for k in pairs(PERF.skinTarget) do PERF.skinTarget[k] = nil end
    local cch = F.cache()
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag and bag.weapon_skin_list then
            for weaponID, entry in pairs(bag.weapon_skin_list) do
                weaponID = tonumber(weaponID)
                local insID = tonumber(entry and (entry.skin_id or entry.skinId)) or 0
                if weaponID and weaponID > 0 and insID > 0 then
                    local res
                    if F.isInjectedIns(insID) then
                        res = tonumber(R.insToRes[insID])
                    else
                        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                        local d = wd:GetValidHallDepotItemDataByInsID(insID)
                            or wd:GetHallDepotItemDataByInsID(insID)
                        res = d and tonumber(d.resID)
                    end
                    if res and res > 0 and F.isValidWeaponPersistEntry(weaponID, res) then
                        cch.weapons[weaponID] = { resID = res, insID = insID }
                    end
                end
            end
        end
    end)
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        if Arm.rsp_list and Arm.rsp_list.install_list then
            for weaponID, entry in pairs(Arm.rsp_list.install_list) do
                weaponID = tonumber(weaponID)
                local insID = tonumber(entry and entry.skin_id) or 0
                if weaponID and weaponID > 0 and insID > 0 then
                    local res
                    if F.isInjectedIns(insID) then
                        res = tonumber(R.insToRes[insID])
                    else
                        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                        local d = wd:GetValidHallDepotItemDataByInsID(insID)
                            or wd:GetHallDepotItemDataByInsID(insID)
                        res = d and tonumber(d.resID)
                    end
                    if res and res > 0 and F.isValidWeaponPersistEntry(weaponID, res) then
                        cch.weapons[weaponID] = { resID = res, insID = insID }
                    end
                end
            end
        end
    end)
    F.syncHatCacheFromLobby()
    F.syncFaceCacheFromLobby()
    F.syncBodyCacheFromLobby()
end

function F.getCachedWeaponSkin(weaponID)
    weaponID = tonumber(weaponID) or 0
    if weaponID <= 0 then return nil end
    F.syncWeaponCacheFromLobby()
    local w = F.cache().weapons[weaponID]
    if w and w.resID and w.resID > 0 then return w.resID end
    return nil
end

function F.getMatchWeaponSkin(weaponID)
    weaponID = tonumber(weaponID) or 0
    local fromCache = F.getCachedWeaponSkin(weaponID)
    if fromCache then return fromCache end
    if MATCH_CONFIG.weaponSkins then
        local fixed = tonumber(MATCH_CONFIG.weaponSkins[weaponID])
        if fixed and fixed > 0 then return fixed end
    end
    return nil
end

function F.removeRoleWearBySubType(st, filterFn)
    st = tonumber(st)
    if not st then return end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local AvatarData = require("client.logic.data.AvatarData")
    for _, ins in pairs(AvatarData.GetRoleWear()) do
        ins = tonumber(ins)
        if ins and ins > 0 then
            local d = wd:GetHallDepotItemDataByInsID(ins)
            if d and tonumber(d.itemSubType) == st then
                local res = tonumber(d.resID)
                if not filterFn or filterFn(res, d) then
                    AvatarData.RemoveRoleWearDataByValue(ins)
                end
            end
        end
    end
end

function F.syncFashionBagRolewear()
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        fbd:SaveRolewearToFashionBag(fbd:GetFashionBagUseIndex())
    end)
end

local _ticker
pcall(function() _ticker = require("common.time_ticker") end)
function F.later(sec, fn)
    if _G.SetTimer then pcall(_G.SetTimer, sec, fn) return end
    if _ticker and _ticker.AddTimer then pcall(_ticker.AddTimer, sec, fn) end
end

function F.getPC()
    if slua_GameFrontendHUD then
        local pc = slua_GameFrontendHUD:GetPlayerController()
        if slua.isValid(pc) then return pc end
    end
    local ok, gd = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if ok and gd then
        local pc = gd.GetPlayerController()
        if slua.isValid(pc) then return pc end
    end
    return nil
end

function F.syncVehicleSlotsToDataMgr()
    local cch = F.cache()
    DataMgr.VehicleSlotList = DataMgr.VehicleSlotList or {}
    for subType, slots in pairs(cch.vehicleSlots or {}) do
        local arr = DataMgr.VehicleSlotList[subType]
        if not arr then arr = {}; DataMgr.VehicleSlotList[subType] = arr end
        for k in pairs(arr) do arr[k] = nil end
        for idx, e in pairs(slots or {}) do
            if e and tonumber(e.insID) and tonumber(e.insID) > 0 then
                arr[tonumber(idx)] = tonumber(e.insID)
            end
        end
    end
end

function F.mergeInjectedIntoVehicleSlotList(serverList)
    serverList = serverList or {}
    local cch = F.cache()
    for subType, slots in pairs(cch.vehicleSlots or {}) do
        subType = tonumber(subType)
        if subType and type(slots) == "table" then
            local arr = serverList[subType]
            if not arr then arr = {}; serverList[subType] = arr end
            for idx, e in pairs(slots) do
                idx = tonumber(idx)
                local insID = e and tonumber(e.insID)
                if idx and insID and insID > 0 and F.isInjectedIns(insID) then
                    arr[idx] = insID
                end
            end
        end
    end
    local cfg = PERSIST.configVehicleSlots
    if cfg then
        for subType, slotMap in pairs(cfg) do
            subType = tonumber(subType)
            if subType and type(slotMap) == "table" then
                local arr = serverList[subType]
                if not arr then arr = {}; serverList[subType] = arr end
                for idx, res in pairs(slotMap) do
                    idx, res = tonumber(idx), tonumber(res)
                    local ins = res and R.resToIns[res]
                    if idx and ins and F.isInjectedIns(ins) then
                        arr[idx] = ins
                    end
                end
            end
        end
    end
    return serverList
end

function F.applyVehicleSlotsFromConfigMap(slotMap)
    if not slotMap or not next(slotMap) then return false end
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    local any = false
    for subType, slots in pairs(slotMap) do
        subType = tonumber(subType)
        if subType then
            cch.vehicleSlots[subType] = cch.vehicleSlots[subType] or {}
            for idx, res in pairs(slots) do
                idx, res = tonumber(idx), tonumber(res)
                local ins = res and R.resToIns[res]
                if idx and ins then
                    cch.vehicleSlots[subType][idx] = { resID = res, insID = ins }
                    any = true
                end
            end
        end
    end
    return any
end

function F.notifyVehicleSlotUI()
    pcall(function()
        local WRH = require("client.network.Protocol.WardrobeNewHandler")
        WRH.on_depot_modify_combat_vehicle_rsp(0, DataMgr.VehicleSlotList or {})
    end)
end

function F.mergeInjectedVehicleSkinTable(serverTable)
    serverTable = serverTable or {}
    local cfg = PERSIST.configVehicleSlots
    if not cfg then return serverTable end
    for subType, slotMap in pairs(cfg) do
        subType = tonumber(subType)
        if subType and type(slotMap) == "table" then
            local res = tonumber(slotMap[1] or slotMap["1"])
            local ins = res and R.resToIns[res]
            if ins and F.isInjectedIns(ins) then
                serverTable[subType] = ins
            end
        end
    end
    local cch = F.cache()
    for subType, slots in pairs(cch.vehicleSlots or {}) do
        subType = tonumber(subType)
        local e = slots and (slots[1] or slots["1"])
        local insID = e and tonumber(e.insID)
        if subType and insID and insID > 0 and F.isInjectedIns(insID) then
            serverTable[subType] = insID
        end
    end
    return serverTable
end

function F.equipVehicleTypesFromConfig(slotMap)
    slotMap = slotMap or PERSIST.configVehicleSlots
    if not slotMap or not next(slotMap) then return false end
    DataMgr.vehicleSkinInsIDTable = DataMgr.vehicleSkinInsIDTable or {}
    local subTypes = {}
    for st in pairs(slotMap) do
        local n = tonumber(st)
        if n then subTypes[#subTypes + 1] = n end
    end
    table.sort(subTypes)
    local any, lobbyRes, lobbyIns = false, nil, nil
    for _, subType in ipairs(subTypes) do
        local slots = slotMap[subType] or slotMap[tostring(subType)]
        if type(slots) == "table" then
            local res = tonumber(slots[1] or slots["1"])
            local ins = res and R.resToIns[res]
            if ins and F.isInjectedIns(ins) then
                DataMgr.vehicleSkinInsIDTable[subType] = ins
                any = true
                if not lobbyIns then
                    lobbyRes, lobbyIns = res, ins
                end
            end
        end
    end
    if any then
        pcall(function()
            local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
            TabSurveillance.VehicleChange()
        end)
    end
    return any, lobbyRes, lobbyIns
end

function F.applyLobbyVehicleDisplay(resID, insID, showVehicle)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or insID <= 0 then return end
    _G.AddOutfitApplyingConfig = true
    pcall(function() DataMgr.vst_skin = insID end)
    pcall(function()
        local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
        HallThemeUtils.ProcPutOnVehicle({ res_id = resID, instid = insID }, showVehicle ~= false)
    end)
    pcall(F.applyVehicleSkinsToPC)
    _G.AddOutfitApplyingConfig = false
end

function F.setLobbyVehicleManual(subType, resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    subType = tonumber(subType)
    if not insID then return end
    if F.isChassisLightId(resID) or subType == CHASSIS_LIGHT_SUB then return end
    if resID and not F.isVehicleRes(resID) then return end
    if not F.isInjectedIns(insID) and not F.isVehicleRes(resID) then return end
    if not resID then resID = R.insToRes[insID] end
    if not subType and resID then subType = tonumber(F.vehicleSubType(resID)) end
    _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {}
    _G.AddOutfitLobbyVeh.manual = true
    _G.AddOutfitLobbyVeh.subType = subType
    _G.AddOutfitLobbyVeh.resID = resID
    _G.AddOutfitLobbyVeh.insID = insID
    PERSIST.lobbyVehicleSubType = subType
    PERSIST.lobbyVehicleIns = insID
    PERSIST.lobbyVehicleResID = resID
    F.persistMarkDirty()
end

function F.resolveLobbyVehicle(slotMap)
    slotMap = slotMap or PERSIST.configVehicleSlots
    local L = _G.AddOutfitLobbyVeh or {}
    local st = tonumber(PERSIST.lobbyVehicleSubType) or tonumber(L.subType)
    local res = tonumber(PERSIST.lobbyVehicleResID) or tonumber(L.resID)
    if res and res > 0 then
        local ins = R.resToIns[res]
        if ins then
            if not st then st = tonumber(F.vehicleSubType(res)) end
            return res, ins, st
        end
    end
    local ins = tonumber(PERSIST.lobbyVehicleIns) or tonumber(L.insID)
    if ins and F.isInjectedIns(ins) then
        res = R.insToRes[ins] or res
        if not st and res then st = tonumber(F.vehicleSubType(res)) end
        return res, ins, st
    end
    if st and slotMap then
        local slots = slotMap[st] or slotMap[tostring(st)]
        local res = slots and tonumber(slots[1] or slots["1"])
        ins = res and R.resToIns[res]
        if ins then return res, ins, st end
    end
    local subTypes = {}
    for s in pairs(slotMap or {}) do
        local n = tonumber(s)
        if n then subTypes[#subTypes + 1] = n end
    end
    table.sort(subTypes)
    if subTypes[1] then
        st = subTypes[1]
        local slots = slotMap[st] or slotMap[tostring(st)]
        local res = slots and tonumber(slots[1] or slots["1"])
        ins = res and R.resToIns[res]
        if ins then return res, ins, st end
    end
    return nil, nil, nil
end

function F.syncLobbyVehicleResFromIns()
    if PERSIST.lobbyVehicleResID and PERSIST.lobbyVehicleResID > 0 then return end
    local ins = tonumber(PERSIST.lobbyVehicleIns)
    if ins and R.insToRes[ins] then
        PERSIST.lobbyVehicleResID = R.insToRes[ins]
        F.persistMarkDirty()
    end
end

function F.hasExplicitLobbyVehicle()
    local res = tonumber(PERSIST.lobbyVehicleResID)
    local st = tonumber(PERSIST.lobbyVehicleSubType)
    if F.isChassisLightId(res) or st == CHASSIS_LIGHT_SUB then return false end
    if res and res > 0 and not F.isVehicleRes(res) then return false end
    if res and res > 0 then return true end
    if (tonumber(PERSIST.lobbyVehicleIns) or 0) > 0 then return true end
    local L = _G.AddOutfitLobbyVeh
    if L and L.manual and ((tonumber(L.resID) or 0) > 0 or (tonumber(L.insID) or 0) > 0) then return true end
    return false
end

function F.shouldApplyLobbyFromConfig(silent)
    if not F.hasExplicitLobbyVehicle() then return false end
    local _, lobbyIns = F.resolveLobbyVehicle(PERSIST.configVehicleSlots)
    if not lobbyIns then return false end
    local cur = tonumber(DataMgr.vst_skin)
    if cur == lobbyIns then return false end
    return true
end

function F.reapplyVehicleSlotsFromConfig(silent)
    local slotMap = PERSIST.configVehicleSlots
    if not slotMap or not next(slotMap) then return false end
    if not F.applyVehicleSlotsFromConfigMap(slotMap) then return false end
    F.syncVehicleSlotsToDataMgr()
    F.notifyVehicleSlotUI()
    F.equipVehicleTypesFromConfig(slotMap)
    if F.shouldApplyLobbyFromConfig(silent) then
        local lobbyRes, lobbyIns = F.resolveLobbyVehicle(slotMap)
        if lobbyIns then
            F.applyLobbyVehicleDisplay(lobbyRes, lobbyIns, not silent)
        elseif not silent then
            pcall(F.applyVehicleSkinsToPC)
            F.perfInvalidateLobby()
        end
    end
    return true
end

function F.applyHallThemeDisplay(resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or not resID then return false end
    if not F.isInjectedIns(insID) then return false end
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return false
    end
    _G.AddOutfitApplyingTheme = true
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        HT.ProcPutOnHallTheme({ res_id = resID, instid = insID }, nil)
    end)
    _G.AddOutfitApplyingTheme = false
    local cch = F.cache()
    cch.hallThemeRes, cch.hallThemeIns = resID, insID
    return true
end

function F.setHallThemeManual(resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or not F.isInjectedIns(insID) then return end
    if not resID then resID = R.insToRes[insID] end
    _G.AddOutfitLobbyTheme = _G.AddOutfitLobbyTheme or {}
    _G.AddOutfitLobbyTheme.manual = true
    _G.AddOutfitLobbyTheme.resID = resID
    _G.AddOutfitLobbyTheme.insID = insID
    PERSIST.hallThemeResID = resID
    PERSIST.hallThemeIns = insID
    local cch = F.cache()
    cch.hallThemeRes, cch.hallThemeIns = resID, insID
    F.persistMarkDirty()
end

function F.resolveHallTheme()
    local L = _G.AddOutfitLobbyTheme or {}
    local res = tonumber(PERSIST.hallThemeResID) or tonumber(L.resID)
    if res and R.resToIns[res] then return res, R.resToIns[res] end
    local ins = tonumber(PERSIST.hallThemeIns) or tonumber(L.insID)
    if ins and F.isInjectedIns(ins) then return R.insToRes[ins], ins end
    return nil, nil
end

function F.shouldApplyHallThemeFromConfig(silent)
    local _, ins = F.resolveHallTheme()
    if not ins then return false end
    local cur = nil
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        cur = tonumber(HT.GetThemeInstId())
    end)
    if cur == ins then return false end
    if _G.AddOutfitLobbyTheme and _G.AddOutfitLobbyTheme.manual then return true end
    if silent and cur and cur > 0 and F.isInjectedIns(cur) then return false end
    return true
end

function F.putOnHallTheme(insID)
    insID = tonumber(insID)
    if not insID or not F.isInjectedIns(insID) then return false end
    local resID = R.insToRes[insID]
    if F.applyHallThemeDisplay(resID, insID) then
        F.setHallThemeManual(resID, insID)
        return true
    end
    return false
end

function F.reapplyHallThemeFromConfig(silent)
    if not F.shouldApplyHallThemeFromConfig(silent) then return false end
    local res, ins = F.resolveHallTheme()
    if not res or not ins then return false end
    return F.applyHallThemeDisplay(res, ins)
end

function F.syncVehicleCacheFromDataMgr()
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    for subType, slots in pairs(DataMgr.VehicleSlotList or {}) do
        subType = tonumber(subType)
        if subType and type(slots) == "table" then
            cch.vehicleSlots[subType] = cch.vehicleSlots[subType] or {}
            for idx, insID in pairs(slots) do
                idx, insID = tonumber(idx), tonumber(insID)
                if idx and insID and insID > 0 then
                    local res = R.insToRes[insID]
                    if not res then
                        pcall(function()
                            local d = wd:GetHallDepotItemDataByInsID(insID)
                            res = d and tonumber(d.resID)
                        end)
                    end
                    if res and res > 0 then
                        cch.vehicleSlots[subType][idx] = { resID = res, insID = insID }
                    end
                end
            end
        end
    end
end

function F.vehicleSubType(resID)
    local c = F.cfg(resID)
    return c and (c.ItemSubType or c.itemSubType)
end

function F.modifyInjectedVehicleSlot(insID, slotIndex, equip)
    insID = tonumber(insID)
    slotIndex = tonumber(slotIndex)
    if not insID or not slotIndex then return false end
    local resID = R.insToRes[insID]
    if not resID and insID >= INS_BASE then
        pcall(function()
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(insID)
            resID = d and tonumber(d.resID or d.res_id)
        end)
    end
    if not resID then return false end
    local st = F.vehicleSubType(resID)
    if not st or tonumber(st) < 900 then return false end
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    cch.vehicleSlots[st] = cch.vehicleSlots[st] or {}
    if equip then
        for _, slots in pairs(cch.vehicleSlots) do
            for i, e in pairs(slots) do
                if e and tonumber(e.insID) == insID then slots[i] = nil end
            end
        end
        cch.vehicleSlots[st][slotIndex] = { resID = resID, insID = insID }
        PERSIST.configVehicleSlots = PERSIST.configVehicleSlots or {}
        PERSIST.configVehicleSlots[st] = PERSIST.configVehicleSlots[st] or {}
        PERSIST.configVehicleSlots[st][slotIndex] = resID
    else
        local e = cch.vehicleSlots[st][slotIndex]
        if e and tonumber(e.insID) == insID then
            cch.vehicleSlots[st][slotIndex] = nil
            if PERSIST.configVehicleSlots and PERSIST.configVehicleSlots[st] then
                PERSIST.configVehicleSlots[st][slotIndex] = nil
            end
        end
    end
    F.syncVehicleSlotsToDataMgr()
    if equip and slotIndex == 1 then
        DataMgr.vehicleSkinInsIDTable = DataMgr.vehicleSkinInsIDTable or {}
        DataMgr.vehicleSkinInsIDTable[st] = insID
        pcall(function()
            local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
            TabSurveillance.VehicleChange()
        end)
    end
    F.persistMarkDirty()
    F.notifyVehicleSlotUI()
    return true
end

function F.buildVstInBattleFromSlots()
    local vst = {}
    local function insToRes(insID)
        insID = tonumber(insID)
        if not insID or insID <= 0 then return nil end
        local res = R.insToRes[insID]
        if res and res > 0 then return res end
        pcall(function()
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(insID)
            res = d and tonumber(d.resID)
        end)
        if res and res > 0 then return res end
        if insID >= 1000000 and F.cfg(insID) then return insID end
        return nil
    end
    local function fillFromSlots(subType, slots)
        subType = tonumber(subType)
        if not subType or type(slots) ~= "table" then return end
        local resList = {}
        for idx = 1, 8 do
            local val = slots[idx] or slots[tostring(idx)]
            local res = insToRes(val)
            if not res and type(val) == "table" then
                res = tonumber(val.resID or val.res_id)
            end
            if res and res > 0 then resList[#resList + 1] = res end
        end
        if #resList > 0 then vst[subType] = resList end
    end
    for subType, slots in pairs(DataMgr.VehicleSlotList or {}) do
        fillFromSlots(subType, slots)
    end
    if not next(vst) then
        local cch = F.cache()
        for subType, slots in pairs(cch.vehicleSlots or {}) do
            local resList = {}
            for idx = 1, 8 do
                local e = slots[idx]
                local res = e and tonumber(e.resID)
                if res and res > 0 then resList[#resList + 1] = res end
            end
            if #resList > 0 then vst[tonumber(subType)] = resList end
        end
    end
    if not next(vst) then
        local bySub = {}
        for res, _ in pairs(R.resToIns) do
            res = tonumber(res)
            local c = F.cfg(res)
            local st = c and tonumber(F.subType(c))
            if res and st and st >= 900 then
                bySub[st] = bySub[st] or {}
                bySub[st][#bySub[st] + 1] = res
            end
        end
        for st, list in pairs(bySub) do
            table.sort(list)
            vst[st] = list
        end
    end
    return vst
end

function F.isVehicleSkinAllowed(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    if F.isInjectedRes(skinId) then return true end
    for _, list in pairs(F.buildVstInBattleFromSlots()) do
        for _, res in ipairs(list) do
            if tonumber(res) == skinId then return true end
        end
    end
    if R.resToIns[skinId] then
        local c = F.cfg(skinId)
        local st = F.subType(c)
        if st and tonumber(st) >= 900 then return true end
    end
    return false
end

function F.isSkinInVehiclePCList(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    local pc = F.getPC()
    if not slua.isValid(pc) or not pc.VehicleAvatarSkinList then return false end
    local UAvatarUtils = import("AvatarUtils")
    local shape = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
    if shape and shape >= 0 then
        local entry = pc.VehicleAvatarSkinList:Get(shape)
        if entry and entry.SkinList then
            for _, id in pairs(entry.SkinList) do
                if tonumber(id) == skinId then return true end
            end
        end
    end
    return false
end

function F.shouldHandleVehicleSkinClick(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return false end
    return F.isVehicleSkinAllowed(resID) or F.isSkinInVehiclePCList(resID)
end

function F.getMatchVehicle()
    local found = nil
    pcall(function()
        local subs = SubsystemMgr:Get("VehicleControlUISubSystem")
        if subs and subs.GetVehicleUserComponent then
            local uuc = subs:GetVehicleUserComponent()
            if slua.isValid(uuc) and slua.isValid(uuc.Vehicle) then found = uuc.Vehicle end
        end
    end)
    if slua.isValid(found) then return found end
    local pc = F.getPC()
    if slua.isValid(pc) and pc.GetPlayerCharacterSafety then
        local char = pc:GetPlayerCharacterSafety()
        if slua.isValid(char) then
            if char.GetCurrentVehicle then
                local v = char:GetCurrentVehicle()
                if slua.isValid(v) then return v end
            end
            if char.CurrentVehicle and slua.isValid(char.CurrentVehicle) then
                return char.CurrentVehicle
            end
        end
    end
    return nil
end

function F.applyClientVehicleSkin(skinId, vehicle, pc)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    pc = pc or F.getPC()
    vehicle = vehicle or F.getMatchVehicle()
    if not slua.isValid(vehicle) then return false end

    local UAvatarUtils = import("AvatarUtils")
    pcall(function()
        if slua.isValid(pc) then
            pc.ShowVehicleSkin = skinId
            local shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
            if shapeType and shapeType >= 0 and pc.VehicleAvatarList then
                pc.VehicleAvatarList:Add(shapeType, skinId)
            end
        end
    end)

    local applied = false
    local av = nil
    pcall(function()
        if vehicle.GetAvatarComponent then av = vehicle:GetAvatarComponent() end
        if not slua.isValid(av) then av = vehicle.VehicleAvatarComponent_BP end
    end)

    if slua.isValid(av) then
        pcall(function() if av.bIsLobbyAvatar ~= nil then av.bIsLobbyAvatar = false end end)
        pcall(function() if av.CanChangeAvatar ~= nil then av.CanChangeAvatar = true end end)
        pcall(function()
            if slua.isValid(pc) and av.SetVehicleNetAvatarData then
                av:SetVehicleNetAvatarData(pc)
            end
        end)
        pcall(function()
            if av.ChangeItemAvatar then
                av:ChangeItemAvatar(skinId, false)
                applied = true
            elseif av.PreChangeVehicleAvatar then
                av:PreChangeVehicleAvatar(skinId)
                applied = true
            end
        end)
        pcall(function()
            if av.PostChangeItemAvatar then av:PostChangeItemAvatar(false) end
        end)
    end

    pcall(function()
        local battleCls = import("VehicleAvatarComponentBattleBase")
        local battleAv = vehicle:GetComponentByClass(battleCls)
        if slua.isValid(battleAv) then
            if battleAv.ChangeVehicleAvatar then
                battleAv:ChangeVehicleAvatar(skinId, false)
                applied = true
            end
            pcall(function()
                local VehiclePlateLicenseUtil = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
                local uid = pc and pc.PlayerUID or 0
                local bTire = VehiclePlateLicenseUtil.NeedOpenHighTire(tonumber(uid), skinId)
                if battleAv.PreChangeHighTireLight then
                    battleAv:PreChangeHighTireLight(skinId, bTire)
                end
            end)
        end
    end)

    pcall(function()
        if vehicle.ChangeVehicleAvatar and slua.isValid(pc) then
            vehicle:ChangeVehicleAvatar(pc)
            applied = true
        end
    end)

    pcall(function() if vehicle.ForceNetUpdate then vehicle:ForceNetUpdate() end end)
    pcall(function() if slua.isValid(pc) and pc.ForceNetUpdate then pc:ForceNetUpdate() end end)
    return applied
end

function F.getVehicleSkinIds()
    local out, seen = {}, {}
    local function add(res)
        res = tonumber(res)
        if res and res > 0 and not seen[res] then
            seen[res] = true
            out[#out + 1] = res
        end
    end
    for _, list in pairs(F.buildVstInBattleFromSlots()) do
        for _, res in ipairs(list) do add(res) end
    end
    for res in pairs(R.resToIns) do
        local c = F.cfg(tonumber(res))
        local st = c and tonumber(F.subType(c))
        if st and st >= 900 then add(res) end
    end
    return out
end

function F.buildVehVst(skinIds)
    local bySub = {}
    for _, skinId in ipairs(skinIds or {}) do
        local subType = 961
        local ok, c = pcall(function() return CDataTable.GetTableData("Item", skinId) end)
        if ok and c and c.ItemSubType then subType = c.ItemSubType end
        bySub[subType] = bySub[subType] or {}
        bySub[subType][#bySub[subType] + 1] = skinId
    end
    return bySub
end

function F.directInjectVehicleSkinList(pc, skinIds)
    if not slua.isValid(pc) or not pc.VehicleAvatarSkinList then return end
    local UAvatarUtils = import("AvatarUtils")
    for _, skinId in ipairs(skinIds or {}) do
        local shapeType = nil
        pcall(function() shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId) end)
        if shapeType and shapeType >= 0 then
            pcall(function() pc.VehicleAvatarList:Add(shapeType, skinId) end)
            local entry = pc.VehicleAvatarSkinList:Get(shapeType)
            if entry and entry.SkinList then
                pcall(function() entry.SkinList:Add(skinId) end)
            end
        end
    end
end

function F.mergeVstIntoPlayerInfo(playerInfo)
    if not playerInfo then return end
    F.syncVehicleCacheFromDataMgr()
    local vst = F.buildVehVst(F.getVehicleSkinIds())
    if not next(vst) then return end
    playerInfo.vst_in_battle = playerInfo.vst_in_battle or {}
    for subType, list in pairs(vst) do
        playerInfo.vst_in_battle[subType] = list
    end
    local first
    for _, list in pairs(vst) do first = list[1]; break end
    if first and first > 0 then playerInfo.vst_skin = first end
end

function F.applyVehicleSkinsToPC(pc)
    pc = pc or F.getPC()
    if not slua.isValid(pc) then return false end
    local skinIds = F.getVehicleSkinIds()
    if #skinIds == 0 then return false end
    local vst = F.buildVehVst(skinIds)
    local avatarList, avatarSkinList = {}, {}
    for _, skinList in pairs(vst) do
        local itemArray = {}
        for _, resid in ipairs(skinList) do
            if resid and resid > 0 then
                itemArray[#itemArray + 1] = { ItemTableID = resid, Count = 1 }
                avatarList[#avatarList + 1] = { ItemTableID = resid, Count = 1 }
            end
        end
        if #itemArray > 0 then
            avatarSkinList[#avatarSkinList + 1] = { Items = itemArray }
        end
    end
    pcall(function() pc.bEnableFuzzyAvatarOnClient = false end)
    pcall(function() pc.ShowVehicleSkin = skinIds[1] end)
    if #avatarList > 0 then
        pcall(function()
            pc.InitialVehicleAvatarList = avatarList
            pc:InitVehicleAvatarList()
        end)
    end
    if #avatarSkinList > 0 then
        pcall(function()
            pc.InitialVehicleAvatarSkinList = avatarSkinList
            pc:InitVehicleAvatarSkinList()
        end)
    end
    F.directInjectVehicleSkinList(pc, skinIds)
    return true
end

function F.serverChangeVehicleAvatar(skinId, pc)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    pc = pc or F.getPC()
    if not slua.isValid(pc) then return false end

    F.applyVehicleSkinsToPC(pc)

    pcall(function()
        pc.ShowVehicleSkin = skinId
        local UAvatarUtils = import("AvatarUtils")
        local shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
        if shapeType and shapeType >= 0 and pc.VehicleAvatarList then
            pc.VehicleAvatarList:Add(shapeType, skinId)
        end
        F.directInjectVehicleSkinList(pc, { skinId })
    end)

    local ok = false
    pcall(function()
        if pc.ServerChangeVehicleAvatar then
            pc:ServerChangeVehicleAvatar(skinId)
            ok = true
        end
    end)

    pcall(function()
        if pc.PlayerState and slua.isValid(pc.PlayerState) then
            pc.PlayerState.nVst_skin = skinId
        end
    end)

    pcall(function() pc:ForceNetUpdate() end)
    return ok
end

_G.AddOutfitVehSel = _G.AddOutfitVehSel or { override = nil, overrideVehicle = nil, byShape = {} }
local VEHSEL = _G.AddOutfitVehSel
_G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or { manual = false, subType = nil, resID = nil, insID = nil }
local _vehTickLastApply = 0
local VEH_SWITCH_EFFECT_ID = 7303001

function F.prepVehicleSwitchEffect(av, vehicle)
    if not slua.isValid(av) then return end
    if not F.isInRealMatch() then
        pcall(function() av.curSwitchEffectId = 0 end)
        return
    end
    pcall(function()
        av.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
        local defaultId = 0
        pcall(function() defaultId = tonumber(av:GetDefaultAvatarID()) or 0 end)
        local curId = 0
        if slua.isValid(vehicle) then
            pcall(function() curId = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) or 0 end)
            if curId <= 0 then
                pcall(function() curId = tonumber(vehicle.ClientUsedAvatarID) or 0 end)
            end
        end
        if curId <= 0 then curId = defaultId end
        if not av.lastEquipedAvatarId or av.lastEquipedAvatarId <= 0 then
            av.lastEquipedAvatarId = curId > 0 and curId or defaultId
        end
    end)
end

function F.isParachuteRes(resID)
    return F.subType(F.cfg(tonumber(resID))) == PARACHUTE_SUB
end

function F.isGlideRes(resID)
    resID = tonumber(resID)
    if not resID then return false end
    local st = F.subType(F.cfg(resID))
    if GLIDER_SUBS[st] then return true end
    local ok, r = pcall(function()
        local MDH = require("client.logic.avatar.ModelDisplayTypeHelper")
        if MDH.IsGlideByItemID and MDH.IsGlideByItemID(resID) then return true end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        return wd.IsGlideType(st)
    end)
    return ok and r == true
end

function F.isVehicleRes(resID)
    resID = tonumber(resID)
    if not resID or F.isChassisLightId(resID) then return false end
    local st = tonumber(F.subType(F.cfg(resID)))
    return st and st >= 900 and st < 7000 and st ~= CHASSIS_LIGHT_SUB
end

function F.ensureInjectedItemAlive(entity, resID, insID)
    entity = entity or F.getEntity()
    insID = tonumber(insID) or (resID and R.resToIns[tonumber(resID)])
    resID = tonumber(resID) or (insID and R.insToRes[insID])
    if not entity or not insID then return end
    pcall(function()
        local d = entity:GetDataByInsID(insID)
        if d then
            d.expire_ts = 0
            d.expireTS = 0
            d.valid_hours = 0
        end
    end)
end

function F.sanitizeAllInjectedExpire()
    local entity = F.getEntity()
    if not entity then return end
    for res, ins in pairs(R.resToIns) do
        F.ensureInjectedItemAlive(entity, res, ins)
    end
end

function F.putOnVehicle(insID)
    insID = tonumber(insID)
    if not insID then return false end
    local resID = R.insToRes[insID]
    if not resID or not F.isVehicleRes(resID) then return false end
    F.ensureInjectedItemAlive(nil, resID, insID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return false
    end
    local item = {
        res_id = resID, resID = resID,
        instid = insID, ins_id = insID, insID = insID,
        expire_ts = 0, expireTS = 0, count = 1,
    }
    local WRH = require("client.network.Protocol.WardRobeHandler")
    WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    F.setLobbyVehicleManual(F.vehicleSubType(resID), resID, insID)
    pcall(function()
        local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
        TabSurveillance.VehicleChange()
    end)
    pcall(function()
        if EventSystem and EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_ITEM_LIST then
            EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
        end
    end)
    return true
end

function F.isChassisLightId(id)
    return CHASSIS_LIGHT_IDS[tonumber(id)] == true
end

function F.getDesiredChassisLight(vehicleSkinId)
    vehicleSkinId = tonumber(vehicleSkinId)
    local map = PERSIST.configChassisLightMap
    if vehicleSkinId and map and map[vehicleSkinId] then
        local v = tonumber(map[vehicleSkinId])
        if F.isChassisLightId(v) then return v end
    end
    local def = tonumber(PERSIST.configChassisLight) or DEFAULT_CHASSIS_LIGHT
    return F.isChassisLightId(def) and def or DEFAULT_CHASSIS_LIGHT
end

function F.saveChassisLight(vehicleSkinId, lightId)
    vehicleSkinId = tonumber(vehicleSkinId)
    lightId = tonumber(lightId)
    if not F.isChassisLightId(lightId) then return end
    PERSIST.configChassisLightMap = PERSIST.configChassisLightMap or {}
    if vehicleSkinId and vehicleSkinId > 0 then
        PERSIST.configChassisLightMap[vehicleSkinId] = lightId
    else
        PERSIST.configChassisLight = lightId
    end
    F.requestResourceDownload(lightId)
    F.persistMarkDirty()
end

function F.getVehicleLicenseComp(vehicle)
    if not slua.isValid(vehicle) then return nil end
    local lic = nil
    pcall(function()
        if vehicle.GetLicenseComponent then lic = vehicle:GetLicenseComponent() end
    end)
    if slua.isValid(lic) then return lic end
    pcall(function() lic = vehicle.BP_Lobby_VehicleLicenseComponent end)
    if slua.isValid(lic) then return lic end
    pcall(function()
        local cls = import("VehicleLicenseNumberComponent")
        lic = vehicle:GetComponentByClass(cls)
    end)
    return slua.isValid(lic) and lic or nil
end

function F.applyVehicleChassisLight(vehicle, skinId, lightId)
    -- [FIX VIP] Nếu tắt Mod Skin thì bỏ qua không load đèn gầm
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return false end 
    
    skinId = tonumber(skinId)
    lightId = tonumber(lightId) or F.getDesiredChassisLight(skinId)
    if not F.isChassisLightId(lightId) then return false end
    if not slua.isValid(vehicle) then return false end
    if skinId and skinId > 0 then
        F.requestResourceDownload(skinId)
    end
    F.requestResourceDownload(lightId)
    local applied = false
    pcall(function()
        if vehicle.SetChassisLightShowData then
            vehicle:SetChassisLightShowData(lightId)
            applied = true
        end
    end)
    local lic = F.getVehicleLicenseComp(vehicle)
    if not slua.isValid(lic) then return applied end
    pcall(function()
        local vid = skinId
        if not vid or vid <= 0 then
            pcall(function()
                if vehicle.GetAvatarId then vid = tonumber(vehicle:GetAvatarId()) end
            end)
        end
        if not vid or vid <= 0 then
            pcall(function() vid = tonumber(lic.LicensePlate and lic.LicensePlate.ItemID) end)
        end
        if vid and vid > 0 then
            lic.curVehicleAvatarId = vid
            if lic.ChangeNetData_ItemID then
                lic:ChangeNetData_ItemID(vid)
            elseif lic.LicensePlate then
                lic.LicensePlate.ItemID = vid
            end
        end
        if lic.LicensePlate then
            lic.LicensePlate.ChassisLightId = lightId
        end
        if lic.SetChassisLightData and vid and vid > 0 then
            lic:SetChassisLightData(vid, lightId)
        elseif lic.PreChangeChassisLight then
            lic:PreChangeChassisLight()
        end
        applied = true
    end)
    return applied
end

function F.scheduleChassisLightApply(vehicle, skinId)
    skinId = tonumber(skinId)
    local vref = slua.isValid(vehicle) and vehicle or nil
    local function try()
        local v = slua.isValid(vref) and vref or F.getCurrentVehicleForSkin()
        if slua.isValid(v) then
            F.applyVehicleChassisLight(v, skinId)
        end
    end
    F.later(0.4, try)
    F.later(1.1, try)
end

function F.getVehicleShape(vehicle)
    if not slua.isValid(vehicle) then return nil end
    local shape = vehicle.VehicleShapeType
    if shape and tonumber(shape) >= 0 then return tonumber(shape) end
    pcall(function()
        local UAvatarUtils = import("AvatarUtils")
        local defId = vehicle.AvatarDefaultCfg and vehicle.AvatarDefaultCfg.TypeSpecificID
        if defId and tonumber(defId) > 0 then
            shape = UAvatarUtils.GetVehicleShapeBySkinID(tonumber(defId))
        end
    end)
    return shape and tonumber(shape) >= 0 and tonumber(shape) or nil
end

function F.getDesiredVehicleSkinForShape(shape)
    shape = tonumber(shape)
    if not shape or shape < 0 then return nil end
    F.syncVehicleCacheFromDataMgr()
    local UAvatarUtils = import("AvatarUtils")
    local vst = F.buildVstInBattleFromSlots()
    for _, list in pairs(vst) do
        local skin = list and tonumber(list[1])
        if skin and skin > 0 then
            local s = UAvatarUtils.GetVehicleShapeBySkinID(skin)
            if s == shape then return skin end
        end
    end
    local pc = F.getPC()
    if slua.isValid(pc) and pc.VehicleAvatarList then
        local skin = tonumber(pc.VehicleAvatarList:Get(shape))
        if skin and skin > 0 then return skin end
    end
    return nil
end

function F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(vehicle) then return nil end
    local av = nil
    pcall(function() av = vehicle.VehicleAvatar end)
    if slua.isValid(av) then return av end
    pcall(function() if vehicle.GetAvatarComponent then av = vehicle:GetAvatarComponent() end end)
    if slua.isValid(av) then return av end
    pcall(function() av = vehicle.VehicleAvatarComponent_BP end)
    if slua.isValid(av) then return av end
    return nil
end

function F.getCurrentVehicleForSkin()
    local char = F.getLocalChar()
    if char and slua.isValid(char) then
        local v = nil
        pcall(function() v = char.CurrentVehicle end)
        if slua.isValid(v) then return v end
    end
    return F.getMatchVehicle()
end

function F.forceVehicleAvatar(skinId, vehicle)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    if not F.isResourcesReady(skinId) then
        F.requestResourceDownload(skinId)
        return false
    end
    vehicle = slua.isValid(vehicle) and vehicle or F.getCurrentVehicleForSkin()
    if not slua.isValid(vehicle) then return false end
    local av = F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(av) then return false end
    local applied = false
    F.prepVehicleSwitchEffect(av, vehicle)
    pcall(function() if av.CanChangeAvatar ~= nil then av.CanChangeAvatar = true end end)
    pcall(function()
        av:ChangeItemAvatar(skinId, true)
        applied = true
        _G.CurrentEquipVehicleID = skinId
    end)
    if applied then F.scheduleChassisLightApply(vehicle, skinId) end
    return applied
end

function F.vehicleAvatarTemper()
    local vehicle = F.getCurrentVehicleForSkin()
    if not slua.isValid(vehicle) then return end
    local av = F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(av) then return end

    local defaultId = 0
    pcall(function() defaultId = tonumber(av:GetDefaultAvatarID()) or 0 end)
    if defaultId <= 0 then return end

    local shape = nil
    pcall(function() shape = tonumber(import("AvatarUtils").GetVehicleShapeBySkinID(defaultId)) end)

    local skinId = nil
    if VEHSEL.override and slua.isValid(VEHSEL.overrideVehicle) and VEHSEL.overrideVehicle == vehicle then
        skinId = VEHSEL.override
    end
    if not skinId and shape then skinId = VEHSEL.byShape[shape] end
    if not skinId then skinId = F.getDesiredVehicleSkinForShape(shape) end
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 or skinId == defaultId then return end

    local cur = 0
    pcall(function() cur = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) or 0 end)
    if cur <= 0 then
        pcall(function() cur = tonumber(vehicle.GetVehicleSkinItemID and vehicle:GetVehicleSkinItemID()) or 0 end)
    end
    if cur == skinId then return end

    F.forceVehicleAvatar(skinId, vehicle)
end

function F.vehicleSkinTick()
    F.vehicleAvatarTemper()
    
    -- [FIX VIP] Ép hiển thị Kính & Mặt Nạ liên tục mỗi 1 giây (Bất chấp việc nhặt mũ bảo hiểm)
    pcall(function()
        local char = F.getLocalChar()
        if char then F.matchApplyFaceWear(char) end
    end)

    local now = os.clock()
    if now - _vehTickLastApply < 5.0 then return end
    _vehTickLastApply = now
    F.applyVehicleSkinsToPC()
end

function F.startVehicleSkinTicker()
    pcall(function()
        if not _ticker then return end
        if _G.AddOutfitVehTickerId then return end
        if _ticker.AddTimerLoop then
            _G.AddOutfitVehTickerId = _ticker.AddTimerLoop(1.0, function()
                local fn = _G.AddOutfit and _G.AddOutfit.vehicleSkinTick
                if fn then pcall(fn) end
            end, -1, 1.0)
        end
    end)
end

function F.matchApplyVehicleSkin(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end

    local vehicle = F.getCurrentVehicleForSkin()

    VEHSEL.override = skinId
    VEHSEL.overrideVehicle = slua.isValid(vehicle) and vehicle or nil

    pcall(function()
        local UAvatarUtils = import("AvatarUtils")
        local shape = tonumber(UAvatarUtils.GetVehicleShapeBySkinID(skinId))
        if shape and shape >= 0 then VEHSEL.byShape[shape] = skinId end
        local av = F.getVehicleAvatarComp(vehicle)
        if slua.isValid(av) then
            local defaultId = tonumber(av:GetDefaultAvatarID()) or 0
            if defaultId > 0 then
                local defShape = tonumber(UAvatarUtils.GetVehicleShapeBySkinID(defaultId))
                if defShape and defShape >= 0 then VEHSEL.byShape[defShape] = skinId end
            end
        end
    end)

    F.applyVehicleSkinsToPC(F.getPC())
    local ok = F.forceVehicleAvatar(skinId, vehicle)
    F.startVehicleSkinTicker()
    return ok
end

function F.autoApplyVehicleSkinOnEnter(vehicle)
    if not (_G.LexusConfig and _G.LexusConfig.ModSkin == true) then return end
    if not slua.isValid(vehicle) then return end
    F.syncVehicleCacheFromDataMgr()
    F.applyVehicleSkinsToPC(F.getPC())
    F.startVehicleSkinTicker()
    F.later(0.35, function() pcall(F.vehicleAvatarTemper) end)
    F.later(0.9, function() pcall(F.vehicleAvatarTemper) end)
    F.later(0.5, function()
        local skinId = nil
        pcall(function() skinId = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) end)
        F.scheduleChassisLightApply(vehicle, skinId)
    end)
end

local function GetOutfitConfigPaths(fileName)
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName,
        "ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../ShadowTrackerExtra/Saved/Paks/" .. fileName
    }
    pcall(function()
        if os and os.getenv then
            local homeDir = os.getenv("HOME")
            if homeDir and homeDir ~= "" then
                table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName)
            end
        end
    end)
    return paths
end

local CONFIG_PATHS = GetOutfitConfigPaths("03153875433_outfit.json")

local PERSIST_SLOTS = {
    { "outfit", "outfitRes", "outfitIns", "AddOutfitLastLobbyOutfitRes" },
    { "tshirt", "tshirtRes", "tshirtIns", "AddOutfitLastLobbyTshirtRes" },
    { "pants",  "pantsRes",  "pantsIns",  "AddOutfitLastLobbyPantsRes"  },
    { "shoes",  "shoesRes",  "shoesIns",  "AddOutfitLastLobbyShoesRes"  },
    { "hat",    "hatRes",    "hatIns",    "AddOutfitLastLobbyHatRes"    },
    { "mask",   "maskRes",   "maskIns",   "AddOutfitLastLobbyMaskRes"   },
    { "glass",  "glassRes",  "glassIns",  "AddOutfitLastLobbyGlassRes"  },
    { "bag",    "bagRes",    "bagIns",    "AddOutfitLastLobbyBagRes"    },
    { "helmet", "helmetRes", "helmetIns", "AddOutfitLastLobbyHelmetRes" },
    { "parachute", "parachuteRes", "parachuteIns", "AddOutfitLastLobbyParachuteRes" },
    { "glider", "gliderRes", "gliderIns", "AddOutfitLastLobbyGliderRes" },
    { "gloves", "glovesRes", "glovesIns", "AddOutfitLastLobbyGlovesRes" },
}

function F.isPersistableWearRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return false end
    if F.isInjectedRes(resID) then return true end
    if F.isParachuteRes(resID) or F.isGlideRes(resID) then return true end
    if PERSIST.configSlots then
        for _, v in pairs(PERSIST.configSlots) do
            if tonumber(v) == resID then return true end
        end
    end
    return false
end

function F.persistRememberSlot(slotName, resID)
    slotName = slotName and tostring(slotName)
    resID = tonumber(resID)
    if not slotName or not resID or resID <= 0 then return end
    PERSIST.configSlots = PERSIST.configSlots or {}
    PERSIST.configSlots[slotName] = resID
end

function F.persistForgetSlot(slotName)
    if PERSIST.configSlots and slotName then
        PERSIST.configSlots[tostring(slotName)] = nil
    end
end

function F.persistLoadSlotsFromSaved(saved)
    if type(saved) ~= "table" then return end
    PERSIST.configSlots = PERSIST.configSlots or {}
    for _, s in ipairs(PERSIST_SLOTS) do
        local res = tonumber(saved[s[1]])
        if res and res > 0 then PERSIST.configSlots[s[1]] = res end
    end
    F.applyPersistSlotsToCache()
end

function F.resolveInsForRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return nil end
    if R.resToIns[resID] then return R.resToIns[resID] end
    local ins
    pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local list = wd.GetHallDepotItemListByResID and wd:GetHallDepotItemListByResID(resID)
        if list then
            for _, v in pairs(list) do
                local id = tonumber(v.insID or v.instid or v.ins_id)
                if id and id > 0 then ins = id break end
            end
        end
        if not ins then
            local d = wd.GetValidHallDepotItemDataByInsID and wd:GetValidHallDepotItemDataByInsID(resID)
            if not d and wd.GetHallDepotItemDataByResID then
                d = wd:GetHallDepotItemDataByResID(resID)
            end
            if d then ins = tonumber(d.insID or d.instid or d.ins_id) end
        end
    end)
    return ins
end

function F.applyPersistSlotsToCache()
    if not PERSIST.configSlots then return end
    local cch = F.cache()
    for _, s in ipairs(PERSIST_SLOTS) do
        local slotName, cacheResKey, cacheInsKey, globalKey = s[1], s[2], s[3], s[4]
        local res = tonumber(PERSIST.configSlots[slotName])
        if res and res > 0 then
            cch[cacheResKey] = res
            _G[globalKey] = res
            local ins = F.resolveInsForRes(res)
            if ins and ins > 0 then cch[cacheInsKey] = ins end
        end
    end
end

function F.getDesiredGliderRes()
    F.applyPersistSlotsToCache()
    local r = tonumber(PERSIST.configSlots and PERSIST.configSlots.glider)
    if r and r > 0 then return r end
    F.syncAirborneCacheFromLobby()
    return F.getDesiredWear("gliderRes", "gliderRes", "AddOutfitLastLobbyGliderRes")
end

function F.getDesiredParachuteRes()
    F.applyPersistSlotsToCache()
    local r = tonumber(PERSIST.configSlots and PERSIST.configSlots.parachute)
    if r and r > 0 then return r end
    F.syncAirborneCacheFromLobby()
    return F.getDesiredWear("parachuteRes", "parachuteRes", "AddOutfitLastLobbyParachuteRes")
end

function F.getAvatarComp2(char)
    if not char or not slua.isValid(char) then return nil end
    local comp
    pcall(function()
        if char.getAvatarComponent2 then
            comp = char:getAvatarComponent2()
        end
        if (not comp or not slua.isValid(comp)) and char.AvatarComponent2 then
            comp = char.AvatarComponent2
        end
        if (not comp or not slua.isValid(comp)) and char.CharacterAvatarComp2_BP then
            comp = char.CharacterAvatarComp2_BP
        end
    end)
    return comp
end

function F.isCharacterAirborne(char)
    if not char or not slua.isValid(char) then return false end
    local ok, r = pcall(function()
        local EParachuteState = import("EParachuteState")
        local st = char.ParachuteState
        return st and st ~= EParachuteState.PS_None
    end)
    return ok and r == true
end

function F.reapplyWeaponsFromConfig()
    local wmap = F.sanitizeConfigWeapons(PERSIST.configWeapons)
    local dropped = false
    for k in pairs(PERSIST.configWeapons or {}) do
        if not wmap[tonumber(k) or k] then dropped = true break end
    end
    PERSIST.configWeapons = wmap
    if dropped then F.persistMarkDirty() end
    if not next(wmap) then return false end
    local cch = F.cache()
    local any = false
    for wid, res in pairs(wmap) do
        wid, res = tonumber(wid), tonumber(res)
        local ins = res and R.resToIns[res]
        if wid and ins and F.isInjectedIns(ins) then
            cch.weapons[wid] = { resID = res, insID = ins }
            if F.equipWeaponSkin(wid, ins) then
                any = true
            else
                F.syncWeaponArmorySilent(wid, ins)
            end
        end
    end
    return any
end

function F.persistEncode()
    local cch = F.cache()
    local parts = {}
    for _, s in ipairs(PERSIST_SLOTS) do
        local res = tonumber(PERSIST.configSlots and PERSIST.configSlots[s[1]])
            or tonumber(cch[s[2]])
        if res and res > 0 and F.isPersistableWearRes(res) then
            parts[#parts + 1] = string.format('  "%s": %d', s[1], res)
        end
    end
    local wparts = {}
    local wmap = {}
    for wid, res in pairs(F.sanitizeConfigWeapons(PERSIST.configWeapons)) do
        wmap[wid] = res
    end
    for wid, w in pairs(cch.weapons or {}) do
        local res = w and tonumber(w.resID)
        wid = tonumber(wid)
        if F.isValidWeaponPersistEntry(wid, res) then wmap[wid] = res end
    end
    for wid, res in pairs(wmap) do
        wparts[#wparts + 1] = string.format('    "%d": %d', wid, res)
    end
    table.sort(wparts)
    parts[#parts + 1] = '  "weapons": {\n' .. table.concat(wparts, ",\n") .. "\n  }"
    local vparts = {}
    local function appendVehicleSlots(src)
        for subType, slots in pairs(src or {}) do
            local sparts = {}
            if type(slots) == "table" then
                for idx, val in pairs(slots) do
                    local res = type(val) == "table" and tonumber(val.resID) or tonumber(val)
                    if res and res > 0 then
                        sparts[#sparts + 1] = string.format('      "%d": %d', tonumber(idx), res)
                    end
                end
            end
            table.sort(sparts)
            if #sparts > 0 then
                vparts[#vparts + 1] = string.format('    "%d": {\n%s\n    }', tonumber(subType), table.concat(sparts, ",\n"))
            end
        end
    end
    local hasCacheSlots = false
    for _ in pairs(cch.vehicleSlots or {}) do hasCacheSlots = true; break end
    if hasCacheSlots then
        appendVehicleSlots(cch.vehicleSlots)
    elseif PERSIST.configVehicleSlots then
        appendVehicleSlots(PERSIST.configVehicleSlots)
    end
    table.sort(vparts)
    parts[#parts + 1] = '  "vehicleSlots": {\n' .. table.concat(vparts, ",\n") .. "\n  }"
    if PERSIST.lobbyVehicleSubType and PERSIST.lobbyVehicleSubType > 0
        and PERSIST.lobbyVehicleSubType ~= CHASSIS_LIGHT_SUB
        and not F.isChassisLightId(PERSIST.lobbyVehicleResID)
        and F.isVehicleRes(PERSIST.lobbyVehicleResID) then
        parts[#parts + 1] = string.format('  "lobbyVehicleSubType": %d', PERSIST.lobbyVehicleSubType)
    end
    if PERSIST.lobbyVehicleResID and PERSIST.lobbyVehicleResID > 0
        and F.isVehicleRes(PERSIST.lobbyVehicleResID) then
        parts[#parts + 1] = string.format('  "lobbyVehicleResID": %d', PERSIST.lobbyVehicleResID)
    end
    if PERSIST.lobbyVehicleIns and PERSIST.lobbyVehicleIns > 0
        and F.isVehicleRes(PERSIST.lobbyVehicleResID or R.insToRes[PERSIST.lobbyVehicleIns]) then
        parts[#parts + 1] = string.format('  "lobbyVehicleIns": %d', PERSIST.lobbyVehicleIns)
    end
    local hres = tonumber(cch.hallThemeRes) or tonumber(PERSIST.hallThemeResID)
    if hres and hres > 0 and F.isInjectedRes(hres) then
        parts[#parts + 1] = string.format('  "hallTheme": %d', hres)
    end
    local cl = tonumber(PERSIST.configChassisLight)
    if F.isChassisLightId(cl) then
        parts[#parts + 1] = string.format('  "chassisLight": %d', cl)
    end
    local cmap = PERSIST.configChassisLightMap
    if cmap and next(cmap) then
        local cparts = {}
        for vid, lid in pairs(cmap) do
            vid, lid = tonumber(vid), tonumber(lid)
            if vid and vid > 0 and F.isChassisLightId(lid) then
                cparts[#cparts + 1] = string.format('    "%d": %d', vid, lid)
            end
        end
        table.sort(cparts)
        if #cparts > 0 then
            parts[#parts + 1] = '  "chassisLightMap": {\n' .. table.concat(cparts, ",\n") .. "\n  }"
        end
    end
    return "{\n" .. table.concat(parts, ",\n") .. "\n}\n"
end

function F.persistWrite(txt)
    if not (io and io.open) then return false end
    if PERSIST.path then
        local f
        pcall(function() f = io.open(PERSIST.path, "w") end)
        if f then f:write(txt) f:close() return true end
        PERSIST.path = nil
    end
    for _, p in ipairs(CONFIG_PATHS) do
        local f
        pcall(function() f = io.open(p, "w") end)
        if not f then
            pcall(function()
                local dir = p:match("^(.*)/[^/]+$")
                if dir and os and os.execute then os.execute('mkdir -p "' .. dir .. '"') end
            end)
            pcall(function() f = io.open(p, "w") end)
        end
        if f then
            f:write(txt) f:close()
            PERSIST.path = p
            return true
        end
    end
    return false
end

function F.persistFlush()
    if not PERSIST.dirty then return end
    PERSIST.dirty = false
    pcall(function()
        local txt = F.persistEncode()
        if txt == PERSIST.lastWritten then return end
        if F.persistWrite(txt) then
            PERSIST.lastWritten = txt
        end
    end)
end

F.persistMarkDirty = function()
    PERSIST.dirty = true
    if PERSIST.scheduled then return end
    PERSIST.scheduled = true
    F.later(2.0, function()
        PERSIST.scheduled = false
        F.persistFlush()
    end)
end

function F.persistParse(txt)
    if not txt or #txt == 0 then return nil end
    local out = { weapons = {}, vehicleSlots = {} }
    local parsed = false
    pcall(function()
        local t = json and json.decode and json.decode(txt)
        if type(t) == "table" then
            for k, v in pairs(t) do
                if k == "weapons" and type(v) == "table" then
                    for wk, wv in pairs(v) do
                        local wid, res = tonumber(wk), tonumber(wv)
                        if F.isValidWeaponPersistEntry(wid, res) then out.weapons[wid] = res end
                    end
                elseif k == "vehicleSlots" and type(v) == "table" then
                    for stk, slotMap in pairs(v) do
                        local st = tonumber(stk)
                        if st then
                            out.vehicleSlots[st] = out.vehicleSlots[st] or {}
                            for idxStr, res in pairs(slotMap) do
                                local idx, r = tonumber(idxStr), tonumber(res)
                                if idx and r and r > 0 then out.vehicleSlots[st][idx] = r end
                            end
                        end
                    end
                elseif k == "chassisLightMap" and type(v) == "table" then
                    out.chassisLightMap = {}
                    for vk, lv in pairs(v) do
                        local vid, lid = tonumber(vk), tonumber(lv)
                        if vid and lid and F.isChassisLightId(lid) then
                            out.chassisLightMap[vid] = lid
                        end
                    end
                else
                    local n = tonumber(v)
                    if n and n > 0 then out[k] = n end
                end
            end
            parsed = true
        end
    end)
    if not parsed then
        for k, v in txt:gmatch('"([%w_]+)"%s*:%s*(%d+)') do
            local n = tonumber(v)
            if n and n > 0 then
                local wid = tonumber(k)
                if wid and F.isValidWeaponPersistEntry(wid, n) then
                    out.weapons[wid] = n
                elseif not wid then
                    out[k] = n
                end
            end
        end
    end
    return out
end

function F.persistLoadFromDisk()
    if not (io and io.open) then return end
    pcall(function()
        for _, p in ipairs(CONFIG_PATHS) do
            local f
            pcall(function() f = io.open(p, "r") end)
            if f then
                local txt = f:read("*a")
                f:close()
                PERSIST.path = p
                PERSIST.lastWritten = txt
                PERSIST.loaded = F.persistParse(txt)
                F.persistLoadSlotsFromSaved(PERSIST.loaded)
                if PERSIST.loaded and PERSIST.loaded.vehicleSlots then
                    PERSIST.configVehicleSlots = PERSIST.loaded.vehicleSlots
                end
                if PERSIST.loaded and PERSIST.loaded.weapons then
                    local raw = PERSIST.loaded.weapons
                    PERSIST.configWeapons = F.sanitizeConfigWeapons(raw)
                    if next(raw) and not next(PERSIST.configWeapons) then
                        F.persistMarkDirty()
                    elseif next(raw) then
                        for wid, res in pairs(raw) do
                            if not F.isValidWeaponPersistEntry(tonumber(wid), tonumber(res)) then
                                F.persistMarkDirty()
                                break
                            end
                        end
                    end
                end
                PERSIST.lobbyVehicleSubType = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleSubType)
                PERSIST.lobbyVehicleResID = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleResID)
                PERSIST.lobbyVehicleIns = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleIns)
                if PERSIST.lobbyVehicleSubType or PERSIST.lobbyVehicleIns or PERSIST.lobbyVehicleResID then
                    if F.isChassisLightId(PERSIST.lobbyVehicleResID)
                        or PERSIST.lobbyVehicleSubType == CHASSIS_LIGHT_SUB
                        or not F.isVehicleRes(PERSIST.lobbyVehicleResID) then
                        PERSIST.lobbyVehicleSubType = nil
                        PERSIST.lobbyVehicleResID = nil
                        PERSIST.lobbyVehicleIns = nil
                    else
                        _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {}
                        _G.AddOutfitLobbyVeh.manual = true
                        _G.AddOutfitLobbyVeh.subType = PERSIST.lobbyVehicleSubType
                        _G.AddOutfitLobbyVeh.resID = PERSIST.lobbyVehicleResID
                        _G.AddOutfitLobbyVeh.insID = PERSIST.lobbyVehicleIns
                    end
                end
                PERSIST.hallThemeResID = tonumber(PERSIST.loaded and PERSIST.loaded.hallTheme)
                PERSIST.hallThemeIns = nil
                if PERSIST.hallThemeResID then
                    _G.AddOutfitLobbyTheme = _G.AddOutfitLobbyTheme or {}
                    _G.AddOutfitLobbyTheme.manual = true
                    _G.AddOutfitLobbyTheme.resID = PERSIST.hallThemeResID
                end
                PERSIST.configChassisLight = tonumber(PERSIST.loaded and PERSIST.loaded.chassisLight)
                if PERSIST.loaded and PERSIST.loaded.chassisLightMap then
                    PERSIST.configChassisLightMap = PERSIST.loaded.chassisLightMap
                end
                return
            end
        end
    end)
end

function F.persistApplyLoaded()
    local saved = PERSIST.loaded
    if not saved then return end
    PERSIST.loaded = nil
    local cch = F.cache()
    local any = false
    for _, s in ipairs(PERSIST_SLOTS) do
        local res = tonumber(saved[s[1]]) or tonumber(PERSIST.configSlots and PERSIST.configSlots[s[1]])
        if res and res > 0 and not cch[s[2]] then
            local ins = R.resToIns[res]
            if ins then
                cch[s[2]], cch[s[3]] = res, ins
                _G[s[4]] = res
                any = true
            end
        end
    end
    PERSIST.configWeapons = F.sanitizeConfigWeapons(saved.weapons or PERSIST.configWeapons)
    if saved.weapons and F.reapplyWeaponsFromConfig() then
        any = true
    end
    if saved.vehicleSlots then
        PERSIST.configVehicleSlots = saved.vehicleSlots
        if F.reapplyVehicleSlotsFromConfig(true) then
            any = true
        end
    end
    if saved.hallTheme then
        PERSIST.hallThemeResID = tonumber(saved.hallTheme)
        if PERSIST.hallThemeResID and F.reapplyHallThemeFromConfig(true) then
            any = true
        end
    end
    if saved.chassisLight then
        PERSIST.configChassisLight = tonumber(saved.chassisLight)
    end
    if saved.chassisLightMap then
        PERSIST.configChassisLightMap = saved.chassisLightMap
    end
    if any then
        _matchApplied = false
        F.perfInvalidateLobby()
    end
end

function F.getEntity()
    local ok, dc = pcall(require, "client.slua.logic.wardrobe.logic_wardrobe_data_center")
    if not ok or not dc then return nil end
    local ok2, e = pcall(dc.GetWardrobeData)
    return ok2 and e or nil
end

function F.firstInsForRes(entity, resID)
    local arr = entity.ResIDToIndexArrayMap and entity.ResIDToIndexArrayMap[resID]
    if not arr then return nil end
    for _, idx in pairs(arr) do
        local d = entity._data[idx]
        if d and d.count and d.count > 0 then return d.insID end
    end
    return nil
end

function F.injectOne(entity, resID, insID)
    local ownedIns = F.firstInsForRes(entity, resID)
    if ownedIns then
        F.ensureInjectedItemAlive(entity, resID, ownedIns)
        R.resToIns[resID] = ownedIns
        R.insToRes[ownedIns] = resID
        F.indexWeaponSkin(resID, ownedIns)
        return true
    end
    local row = {
        instid = insID,
        res_id = resID,
        count = 1,
        lock_cnt = 0,
        isnew = 0,
        valid_hours = 0,
        expire_ts = 0,
        expireTS = 0,
    }
    entity:AddData(row)
    pcall(function()
        if entity.LoadConfigForData and CDataTable and CDataTable.GetTableData then
            local idx = entity._DataCount
            if idx and entity._data[idx] then
                entity:LoadConfigForData(entity._data[idx], CDataTable.GetTableData)
            end
        end
    end)
    R.insToRes[insID] = resID
    R.resToIns[resID] = insID
    F.indexWeaponSkin(resID, insID)
    return true
end

function F.reviveExpiredOwned(entity)
    entity = entity or F.getEntity()
    if not entity or not entity.bInit or not entity._data then return end
    local now = 0
    pcall(function()
        local TimeUtil = require("client.common.time_util")
        now = tonumber(TimeUtil.GetServerTimeInSec()) or 0
    end)
    if now <= 0 then return false end
    _G.AddOutfitRevived = _G.AddOutfitRevived or {}
    local n = 0
    for i = 1, (entity._DataCount or #entity._data) do
        local d = entity._data[i]
        if d then
            local exp = tonumber(d.expire_ts or d.expireTS) or 0
            local res = tonumber(d.res_id or d.resID)
            local ins = tonumber(d.instid or d.insID)
            if exp > 0 and exp <= now and res and ins and (tonumber(d.count) or 0) > 0 then
                d.expire_ts = 0
                d.expireTS = 0
                d.valid_hours = 0
                _G.AddOutfitRevived[res] = ins
                n = n + 1
            end
        end
    end
    return true
end

function F.mergeRevivedIntoMaps()
    for res, ins in pairs(_G.AddOutfitRevived or {}) do
        if not R.resToIns[res] then
            R.resToIns[res] = ins
            R.insToRes[ins] = res
            F.indexWeaponSkin(res, ins)
        end
    end
end

function F.injectArmory(resID, insID)
    local wid = F.weaponIdFromSkin(resID)
    if not wid then return end
    local Arm = require("client.logic.armory.logic_armory")
    Arm.rsp_list = Arm.rsp_list or { skin_list = {}, install_list = {} }
    Arm.rsp_list.skin_list = Arm.rsp_list.skin_list or {}
    Arm.rsp_list.install_list = Arm.rsp_list.install_list or {}
    if not Arm.rsp_list.skin_list[wid] then Arm.rsp_list.skin_list[wid] = {} end
    Arm.rsp_list.skin_list[wid][resID] = { is_open = 1 }
    Arm.WardrobeInsList = Arm.WardrobeInsList or {}
    Arm.WardrobeInsList[resID] = insID
end

function F.mergeInjectedArmorySkins()
    for _, skins in pairs(R.byWeapon) do
        for resID, insID in pairs(skins) do
            F.injectArmory(resID, insID)
        end
    end
end

function F.injectAll(entity)
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return false end -- Bỏ qua nếu tắt Mod Skin
    entity = entity or F.getEntity()
    if not entity or not entity.bInit then return false end
    local n, nNew = 0, 0
    for i, resID in ipairs(ITEMS) do
        local insID = INS_BASE + i
        local had = R.resToIns[resID] ~= nil
        if F.injectOne(entity, resID, insID) then
            n = n + 1
            if not had then nNew = nNew + 1 end
            local c = F.cfg(resID)
            if GUN_SUB[F.subType(c)] or F.subType(c) == MELEE_ID then
                F.injectArmory(resID, insID)
            end
        end
    end
    if not _G.AddOutfitUnexpireDone then
        local okRev, doneRev = pcall(F.reviveExpiredOwned, entity)
        if okRev and doneRev then _G.AddOutfitUnexpireDone = true end
    end
    F.mergeRevivedIntoMaps()
    F.sanitizeAllInjectedExpire()
    F.ensureInjectedResources()
    return n > 0
end

function F.refreshWardrobe()
    pcall(function()
        if EventSystem and EVENTTYPE_WARDROBE then
            if EVENTID_WARDROBE_UPDATE_ITEM_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
            end
            if EVENTID_WARDROBE_UPDATE_AVATAR_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_AVATAR_LIST)
            end
            if EVENTID_WARDROBE_UPDATE_GUN_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_GUN_LIST, -1)
            end
        end
    end)
end

function F.refreshWardrobeOnce()
    if LOBBY.wardrobeRefreshed then return end
    LOBBY.wardrobeRefreshed = true
    F.refreshWardrobe()
end

function F.scheduleInjectRefresh()
    LOBBY.injectRefreshGen = (LOBBY.injectRefreshGen or 0) + 1
    local gen = LOBBY.injectRefreshGen
    F.later(0.4, function()
        if gen ~= LOBBY.injectRefreshGen then return end
        F.refreshWardrobe()
    end)
end

function F.putOnOutfit(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    if not F.isSuitRes(resID) then
        if F.isTshirtRes(resID) then return F.putOnRoleWear(insID) end
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end

    local suitFilter = function(r) return F.isSuitRes(r) end
    local oldIns, oldRes = F.findWornInsBySubType(OUTFIT_SUB, suitFilter)
    F.removeRoleWearBySubType(OUTFIT_SUB, suitFilter)
    F.saveEquip(resID, insID)

    local slot = PKG_SLOT
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(OUTFIT_SUB)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, resID = resID, count = 1, instid = insID, insID = insID, expire_ts = 0, expireTS = 0, valid_hours = 0 }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function()
        local av = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
        av:AddToWearInfo(OUTFIT_SUB, insID, resID, 0, 0)
        F.syncFashionBagRolewear()
    end)
end

function F.putOnHat(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end
    local st = F.subType(F.cfg(resID)) or HAT_SUB

    local oldIns, oldRes = F.findWornInsBySubType(st)
    if not oldIns and st ~= HAT_SUB then
        oldIns, oldRes = F.findWornInsBySubType(HAT_SUB)
    end
    F.removeRoleWearBySubType(st)
    if st ~= HAT_SUB then F.removeRoleWearBySubType(HAT_SUB) end
    F.saveEquip(resID, insID)

    local slot = 1
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        fbd:SetHeadShow(insID)
        F.syncFashionBagRolewear()
    end)
    F.invalidateSocialWearCache()
end

function F.putOnFaceAccessory(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end
    local st = F.subType(F.cfg(resID)) or tonumber(d.itemSubType)
    if not FACE_SUBS[st] then return end

    local oldIns, oldRes = F.findWornInsBySubType(st)
    F.removeRoleWearBySubType(st)
    F.saveEquip(resID, insID)

    local slot = (st == MASK_SUB) and 2 or 6
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function() F.syncFashionBagRolewear() end)
    F.invalidateSocialWearCache()
end

function F.canRoleWear(resID, st)
    st = st or F.subType(F.cfg(resID))
    if FACE_SUBS[st] or BODY_SUBS[st] then return true end
    if st == GLOVES_SUB then return true end
    if st == OUTFIT_SUB and F.wardrobeTab(resID) == TAB_CLOTHES then return true end
    return false
end

F.putOnRoleWear = function(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end
    local st = F.subType(F.cfg(resID)) or tonumber(d.itemSubType)
    if not F.canRoleWear(resID, st) then return end

    local filterFn
    if st == OUTFIT_SUB then
        filterFn = function(r) return F.wardrobeTab(r) == TAB_CLOTHES end
    end
    local oldIns, oldRes = F.findWornInsBySubType(st, filterFn)
    F.removeRoleWearBySubType(st, filterFn)
    F.saveEquip(resID, insID)

    local slot = PKG_SLOT
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    if BAG_SUBS[st] or HELMET_SUBS[st] then
        pcall(function()
            DataMgr.equipmentSkinInsIDTable = DataMgr.equipmentSkinInsIDTable or {}
            DataMgr.equipmentSkinInsIDTable[st] = insID
            local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
            local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
            if bag then
                if st == 504 or st == 501 then
                    DataMgr.equipmentSkinInsIDTable[504] = insID
                    bag.bag_skin = insID
                elseif st == 505 or st == 502 then
                    DataMgr.equipmentSkinInsIDTable[505] = insID
                    bag.helmet_skin = insID
                end
            end
        end)
    end

    pcall(function() F.syncFashionBagRolewear() end)
    F.invalidateSocialWearCache()
end

function F.putOnGloves(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end

    local oldIns, oldRes = F.findWornInsBySubType(GLOVES_SUB)
    F.removeRoleWearBySubType(GLOVES_SUB)
    F.saveEquip(resID, insID)

    local slot = 8
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(GLOVES_SUB)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern, expire_ts = 0 }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function()
        local logic_wardrobe_avatar = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
        logic_wardrobe_avatar:AddToWearInfo(GLOVES_SUB, insID, resID, d.color or 0, d.pattern or 0)
        DataMgr.UpdateRoleWearData(insID, oldIns or 0)
        logic_wardrobe_avatar:AvatarChange(resID, true, d.color, d.pattern)
    end)
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        if wl.SetClickItemInsId then wl:SetClickItemInsId(insID) end
    end)
    pcall(function()
        if EventSystem and EVENTTYPE_WARDROBE then
            if EVENTID_WARDROBE_UPDATE_ITEM_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
            end
            if EVENTID_WARDROBE_UPDATE_AVATAR_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_AVATAR_LIST)
            end
        end
    end)
    F.invalidateSocialWearCache()
end

function F.ensureDepotItemValid(insID, resID)
    insID = tonumber(insID)
    if not insID then return end
    pcall(function()
        local entity = F.getEntity()
        if entity and entity.GetDataByInsID then
            local d = entity:GetDataByInsID(insID)
            if d then
                d.expire_ts = 0
                if d.expireTS ~= nil then d.expireTS = 0 end
                if d.valid_hours ~= nil then d.valid_hours = 0 end
            end
        end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local hd = wd:GetHallDepotItemDataByInsID(insID)
        if hd then
            hd.expire_ts = 0
            if hd.expireTS ~= nil then hd.expireTS = 0 end
            if hd.valid_hours ~= nil then hd.valid_hours = 0 end
        end
    end)
end

function F.clearItemExpire(itemData, insID, resID)
    F.ensureDepotItemValid(insID, resID)
    if type(itemData) == "table" then
        itemData.expireTS = 0
        itemData.expire_ts = 0
        itemData.expireTs = 0
    end
end

function F.onGlideClick(self, itemData)
    if not itemData then return end
    local insID = tonumber(itemData.ins_id)
    local resID = tonumber(itemData.res_id)
    F.clearItemExpire(itemData, insID, resID)
    local isGlide = resID and F.isGlideRes(resID)
    if not isGlide and itemData.itemSubType then
        isGlide = GLIDER_SUBS[tonumber(itemData.itemSubType)] == true
    end
    if insID and resID and isGlide then
        F.saveEquip(resID, insID)
        if F.putOnGlider(insID) then
            pcall(function()
                if self.ShowGlide then self:ShowGlide(resID) end
                if self.ChangeItemStatus then self:ChangeItemStatus(insID, true) end
            end)
            return
        end
    end
    if _G.AddOutfitGlideClickOrig then
        F.clearItemExpire(itemData, insID, resID)
        return _G.AddOutfitGlideClickOrig(self, itemData)
    end
end

function F.onParachuteClick(self, itemData)
    if not itemData then return end
    local insID = tonumber(itemData.ins_id)
    local resID = tonumber(itemData.res_id)
    F.clearItemExpire(itemData, insID, resID)
    if insID and resID and F.isParachuteRes(resID) then
        F.saveEquip(resID, insID)
        if F.putOnParachute(insID) then
            pcall(function()
                if self.ChangeItemStatus then self:ChangeItemStatus(insID, true) end
            end)
            return
        end
    end
    if _G.AddOutfitParaClickOrig then
        return _G.AddOutfitParaClickOrig(self, itemData)
    end
end

function F.hookAirborneClick()
    pcall(function()
        local WG = require("client.slua.umg.Wardrobe.subtab_gliding")
        if WG then
            if not WG._AddOutfitGlideWrapped then
                WG._AddOutfitGlideWrapped = true
                _G.AddOutfitGlideClickOrig = WG.ClickItem
            end
            WG.ClickItem = function(self, itemData)
                return F.onGlideClick(self, itemData)
            end
        end
        local WP = require("client.slua.umg.Wardrobe.subtab_parachute")
        if WP then
            if not WP._AddOutfitParaWrapped then
                WP._AddOutfitParaWrapped = true
                _G.AddOutfitParaClickOrig = WP.ClickItem
            end
            WP.ClickItem = function(self, itemData)
                return F.onParachuteClick(self, itemData)
            end
        end
    end)
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd and not fbd._AddOutfitAirborneFBHooked then
            fbd._AddOutfitAirborneFBHooked = true
            local oG = fbd.UpdateAircraftOrGliding
            fbd.UpdateAircraftOrGliding = function(self, putOnID, bAircraft)
                local r = oG(self, putOnID, bAircraft)
                local ins = tonumber(putOnID)
                if ins and ins > 0 then
                    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                    local d = wd:GetValidHallDepotItemDataByInsID(ins) or wd:GetHallDepotItemDataByInsID(ins)
                    local res = d and tonumber(d.resID)
                    if res and F.isGlideRes(res) then F.saveEquip(res, ins) end
                end
                return r
            end
            local oP = fbd.UpdateParachute
            if oP then
                fbd.UpdateParachute = function(self, insID)
                    local r = oP(self, insID)
                    local ins = tonumber(insID)
                    if ins and ins > 0 then
                        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                        local d = wd:GetValidHallDepotItemDataByInsID(ins) or wd:GetHallDepotItemDataByInsID(ins)
                        local res = d and tonumber(d.resID)
                        if res and F.isParachuteRes(res) then F.saveEquip(res, ins) end
                    end
                    return r
                end
            end
        end
    end)
    pcall(function()
        if not ModuleManager or not ModuleManager.GetModule then return end
        local FB = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.FashionBagEditUtils)
        if FB and not FB._AddOutfitFBBagHooked then
            FB._AddOutfitFBBagHooked = true
            local o = FB.PutOnFashionBagItem
            FB.PutOnFashionBagItem = function(self, itemData)
                if itemData then
                    F.clearItemExpire(itemData, itemData.ins_id, itemData.res_id)
                end
                local r = o(self, itemData)
                if itemData then
                    local res = tonumber(itemData.res_id)
                    local ins = tonumber(itemData.ins_id)
                    if res and ins and (F.isGlideRes(res) or F.isParachuteRes(res)) then
                        F.saveEquip(res, ins)
                    end
                end
                return r
            end
        end
    end)
end

function F.putOnParachute(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d and tonumber(d.resID)
    end
    if not resID or not F.isParachuteRes(resID) then return false end
    if not R.insToRes[insID] then R.insToRes[insID] = resID end
    F.ensureDepotItemValid(insID, resID)
    F.saveEquip(resID, insID)
    F.ensureInjectedItemAlive(nil, resID, insID)
    local ready = F.isResourcesReady(resID)
    if not ready then F.requestResourceDownload(resID) end
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd.SetParachute then fbd:SetParachute(insID) end
        if fbd.UpdateParachute then fbd:UpdateParachute(insID) end
    end)
    if ready then
        local item = {
            res_id = resID, resID = resID,
            instid = insID, ins_id = insID, insID = insID,
            expire_ts = 0, expireTS = 0, count = 1,
        }
        local WRH = require("client.network.Protocol.WardRobeHandler")
        WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    end
    return true
end

function F.putOnGlider(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d and tonumber(d.resID)
    end
    if not resID or resID <= 0 then return false end
    local st = F.depotSubType(insID, resID)
    if not F.isGlideRes(resID) and not GLIDER_SUBS[st] then return false end
    if not R.insToRes[insID] then R.insToRes[insID] = resID end
    F.ensureDepotItemValid(insID, resID)
    F.saveEquip(resID, insID)
    F.ensureInjectedItemAlive(nil, resID, insID)
    local ready = F.isResourcesReady(resID)
    if not ready then F.requestResourceDownload(resID) end
    local bAircraft = false
    pcall(function()
        local ModelDisplayTypeHelper = require("client.logic.avatar.ModelDisplayTypeHelper")
        local st = F.subType(F.cfg(resID))
        bAircraft = ModelDisplayTypeHelper.IsGlideSmoke(st)
    end)
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd.UpdateAircraftOrGliding then
            fbd:UpdateAircraftOrGliding(insID, bAircraft)
        elseif fbd.SetGliding then
            fbd:SetGliding(insID)
            if DataMgr.UpdateEffect then DataMgr.UpdateEffect(insID) end
        end
    end)
    if ready then
        local item = {
            res_id = resID, resID = resID,
            instid = insID, ins_id = insID, insID = insID,
            expire_ts = 0, expireTS = 0, count = 1,
        }
        local WRH = require("client.network.Protocol.WardRobeHandler")
        WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    end
    return true
end

function F.syncAirborneToDataMgr()
    F.applyPersistSlotsToCache()
    local cch = F.cache()
    local paraRes = F.getDesiredParachuteRes()
    local gliderRes = F.getDesiredGliderRes()
    if paraRes and paraRes > 0 and not cch.parachuteIns then
        cch.parachuteIns = F.resolveInsForRes(paraRes)
        cch.parachuteRes = paraRes
    end
    if gliderRes and gliderRes > 0 and not cch.gliderIns then
        cch.gliderIns = F.resolveInsForRes(gliderRes)
        cch.gliderRes = gliderRes
    end
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if cch.parachuteIns and tonumber(cch.parachuteIns) > 0 then
            if fbd.SetParachute then fbd:SetParachute(cch.parachuteIns) end
            if DataMgr.roleData then DataMgr.roleData.parachute = tostring(cch.parachuteIns) end
        end
        if cch.gliderIns and tonumber(cch.gliderIns) > 0 then
            local bAircraft = false
            if cch.gliderRes then
                pcall(function()
                    local MDH = require("client.logic.avatar.ModelDisplayTypeHelper")
                    bAircraft = not MDH.IsGlideSmoke(F.subType(F.cfg(cch.gliderRes)))
                end)
            end
            if fbd.UpdateAircraftOrGliding then
                fbd:UpdateAircraftOrGliding(cch.gliderIns, bAircraft)
            elseif fbd.SetGliding then
                fbd:SetGliding(cch.gliderIns)
                if DataMgr.UpdateEffect then DataMgr.UpdateEffect(cch.gliderIns) end
            end
            if DataMgr.roleData then
                if bAircraft then
                    DataMgr.roleData.aircraft_put_id = tostring(cch.gliderIns)
                    DataMgr.gliding = cch.gliderIns
                else
                    DataMgr.roleData.gliding = tostring(cch.gliderIns)
                end
            end
        end
    end)
end

function F.putOnGenericInjected(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then return end
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    F.saveEquip(resID, insID)
    local WRH = require("client.network.Protocol.WardRobeHandler")
    WRH.on_depot_put_on_rsp(NET_OK, { res_id = resID, count = 1, instid = insID }, nil, 1, insID, 0)
end

function F.clearEquipCache(resID)
    local st = F.subType(F.cfg(resID))
    local cch = F.cache()
    if st == OUTFIT_SUB then
        if F.wardrobeTab(resID) == TAB_CLOTHES then
            cch.tshirtRes, cch.tshirtIns = nil, nil
            _G.AddOutfitLastLobbyTshirtRes = nil
            F.persistForgetSlot("tshirt")
        else
            cch.outfitRes, cch.outfitIns = nil, nil
            _G.AddOutfitLastLobbyOutfitRes = nil
            F.persistForgetSlot("outfit")
        end
    elseif st == HAT_SUB or HEAD_SUBS[st] then
        cch.hatRes, cch.hatIns = nil, nil
        _G.AddOutfitLastLobbyHatRes = nil
        F.persistForgetSlot("hat")
    elseif st == MASK_SUB then
        cch.maskRes, cch.maskIns = nil, nil
        _G.AddOutfitLastLobbyMaskRes = nil
        F.persistForgetSlot("mask")
    elseif st == GLASS_SUB then
        cch.glassRes, cch.glassIns = nil, nil
        _G.AddOutfitLastLobbyGlassRes = nil
        F.persistForgetSlot("glass")
    elseif st == PANTS_SUB then
        cch.pantsRes, cch.pantsIns = nil, nil
        _G.AddOutfitLastLobbyPantsRes = nil
        F.persistForgetSlot("pants")
    elseif st == SHOES_SUB then
        cch.shoesRes, cch.shoesIns = nil, nil
        _G.AddOutfitLastLobbyShoesRes = nil
        F.persistForgetSlot("shoes")
    elseif BAG_SUBS[st] then
        cch.bagRes, cch.bagIns = nil, nil
        _G.AddOutfitLastLobbyBagRes = nil
        F.persistForgetSlot("bag")
    elseif HELMET_SUBS[st] then
        cch.helmetRes, cch.helmetIns = nil, nil
        _G.AddOutfitLastLobbyHelmetRes = nil
        F.persistForgetSlot("helmet")
    elseif st == PARACHUTE_SUB then
        cch.parachuteRes, cch.parachuteIns = nil, nil
        _G.AddOutfitLastLobbyParachuteRes = nil
        F.persistForgetSlot("parachute")
    elseif F.isGlideRes(resID) then
        cch.gliderRes, cch.gliderIns = nil, nil
        _G.AddOutfitLastLobbyGliderRes = nil
        F.persistForgetSlot("glider")
    elseif st == GLOVES_SUB then
        cch.glovesRes, cch.glovesIns = nil, nil
        _G.AddOutfitLastLobbyGlovesRes = nil
        F.persistForgetSlot("gloves")
    end
    _matchApplied = false
    F.invalidateSocialWearCache()
    F.perfInvalidateLobby()
    F.persistMarkDirty()
end

function F.takeOffInjected(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then return end
    local st = F.subType(F.cfg(resID))

    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        WRH.on_depot_put_down_rsp(NET_OK, { res_id = resID, count = 1 }, insID)
    end)

    pcall(function()
        local AvatarData = require("client.logic.data.AvatarData")
        AvatarData.RemoveRoleWearDataByValue(insID)
    end)
    if st == HAT_SUB or HEAD_SUBS[st] then
        pcall(function()
            local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
            local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
            if bag and tonumber(bag.head_show) == insID then fbd:SetHeadShow(0) end
        end)
    end
    if BAG_SUBS[st] or HELMET_SUBS[st] then
        pcall(function()
            local t = DataMgr.equipmentSkinInsIDTable
            if t then
                for _, k in ipairs({ st, 504, 505 }) do
                    if tonumber(t[k]) == insID then t[k] = 0 end
                end
            end
            local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
            local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
            if bag then
                if tonumber(bag.bag_skin) == insID then bag.bag_skin = 0 end
                if tonumber(bag.helmet_skin) == insID then bag.helmet_skin = 0 end
            end
        end)
    end

    F.clearEquipCache(resID)
    pcall(function() F.syncFashionBagRolewear() end)
end

function F.syncWeaponArmorySilent(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID or not F.isInjectedIns(insID) then return end
    local resID = R.insToRes[insID]
    if not resID then return end
    local Arm = require("client.logic.armory.logic_armory")
    Arm.rsp_list = Arm.rsp_list or { skin_list = {}, install_list = {} }
    Arm.rsp_list.install_list = Arm.rsp_list.install_list or {}
    F.injectArmory(resID, insID)
    Arm.rsp_list.install_list[weaponID] = { skin_id = insID }
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd.UpdateCurrentFashionBagWeaponSkin then
            fbd:UpdateCurrentFashionBagWeaponSkin(weaponID, insID)
        end
    end)
end

function F.equipWeaponSkin(weaponID, insID, forceVisual)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID or not F.isInjectedIns(insID) then return false end
    local resID = R.insToRes[insID]
    if not resID then return false end

    _G.AddOutfitWeaponEquipped = _G.AddOutfitWeaponEquipped or {}
    if not forceVisual and F.isWeaponVisuallyEquipped(weaponID, insID) then
        F.syncWeaponArmorySilent(weaponID, insID)
        return false
    end
    F.saveEquip(resID, insID)

    local Arm = require("client.logic.armory.logic_armory")
    local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
    local HT = require("client.logic.lobby.hall_theme_utils")
    local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")

    F.injectArmory(resID, insID)
    Arm.rsp_list.install_list[weaponID] = { skin_id = insID }
    if fbd.UpdateCurrentFashionBagWeaponSkin then
        fbd:UpdateCurrentFashionBagWeaponSkin(weaponID, insID)
    end

    local bagIdx = fbd:GetFashionBagUseIndex()
    HT.proc_skin_list_chg("weapon_skin", weaponID, insID, bagIdx, {})

    wgl:SetGunID(weaponID)
    wgl:UpdateCurrentGunAvatar(weaponID, insID)

    if EventSystem and EVENTTYPE_ARMORY and EVENTID_ARMORY_EQUIP_STAT_CHANGE then
        EventSystem:postEvent(EVENTTYPE_ARMORY, EVENTID_ARMORY_EQUIP_STAT_CHANGE, resID)
    end
    if EventSystem and EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
        EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, resID)
    end
    _G.AddOutfitWeaponEquipped[weaponID] = insID
    return true
end

local SOCIAL = _G.AddOutfitSocialState or {}
_G.AddOutfitSocialState = SOCIAL
SOCIAL.debGen = SOCIAL.debGen or 0
SOCIAL.wearPatchKey = SOCIAL.wearPatchKey or nil
SOCIAL.snapshotKey = SOCIAL.snapshotKey or nil
SOCIAL.fullSnapshot = SOCIAL.fullSnapshot or nil

function F.socialDebounce(sec, fn)
    SOCIAL.debGen = (SOCIAL.debGen or 0) + 1
    local gen = SOCIAL.debGen
    F.later(sec, function()
        if gen ~= SOCIAL.debGen then return end
        pcall(fn)
    end)
end

function F.getLobbyCurPage()
    local p = nil
    pcall(function()
        local LMC = require("client.slua.logic.lobby.Main.Lobby_Main_Control")
        if LMC.GetCurPage then p = LMC.GetCurPage() end
    end)
    return p
end

function F.isLobbyLeftPage()
    return ENUM_LobbyPageType and F.getLobbyCurPage() == ENUM_LobbyPageType.Left
end

function F.getWeaponSkinResFast()
    local cch = F.cache()
    local wid = tonumber(DataMgr.Weapon_ID) or 0
    local w = wid > 0 and cch.weapons[wid] or nil
    if w and w.resID and w.resID > 0 then return w.resID end
    for _, ww in pairs(cch.weapons) do
        if ww.resID and ww.resID > 0 then return ww.resID end
    end
    return nil
end

function F.resolveLobbyWeaponSkinRes()
    if LOBBY.skinResolved then return LOBBY.cachedSkin end
    local wid = tonumber(DataMgr.Weapon_ID) or 0
    local skin = F.getWeaponSkinResFast()
    if skin and skin > 0 then return skin end

    if wid > 0 then
        local fromMatch = F.getMatchWeaponSkin(wid)
        if fromMatch and fromMatch > 0 then return fromMatch end
    end
    if MATCH_CONFIG.weaponSkins then
        for _, s in pairs(MATCH_CONFIG.weaponSkins) do
            s = tonumber(s)
            if s and s > 0 then return s end
        end
    end

    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        local entry = Arm.rsp_list and Arm.rsp_list.install_list
            and Arm.rsp_list.install_list[wid > 0 and wid or 101004]
        local insID = tonumber(entry and entry.skin_id) or 0
        if insID > 0 and F.isInjectedIns(insID) then
            skin = tonumber(R.insToRes[insID])
        elseif insID > 0 then
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(insID)
            if d and d.resID then skin = tonumber(d.resID) end
        end
    end)
    if skin and skin > 0 then return skin end

    pcall(function()
        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
        if wgl.GetSkinIdByWeaponID and wid > 0 then
            local insID = tonumber(wgl:GetSkinIdByWeaponID(wid)) or 0
            if insID > 0 and F.isInjectedIns(insID) then
                skin = tonumber(R.insToRes[insID])
            end
        end
    end)
    LOBBY.skinResolved = true
    LOBBY.cachedSkin = (skin and skin > 0) and skin or nil
    return LOBBY.cachedSkin
end

function F.resolveLobbyOutfitRes()
    if LOBBY.outfitResolved then return LOBBY.cachedOutfit end
    local cch = F.cache()
    local outfitRes = tonumber(cch.outfitRes) or 0
    if outfitRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = outfitRes
        return outfitRes
    end
    outfitRes = tonumber(_G.AddOutfitLastLobbyOutfitRes) or 0
    if outfitRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = outfitRes
        return outfitRes
    end
    if MATCH_CONFIG.outfitRes and tonumber(MATCH_CONFIG.outfitRes) > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = tonumber(MATCH_CONFIG.outfitRes)
        return LOBBY.cachedOutfit
    end

    local injectedRes, anyRes
    pcall(function()
        local AvatarData = require("client.logic.data.AvatarData")
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local function resFromIns(ins)
            ins = tonumber(ins)
            if not ins or ins <= 0 then return nil end
            if F.isInjectedIns(ins) then return tonumber(R.insToRes[ins]) end
            local d = wd:GetHallDepotItemDataByInsID(ins)
            return d and tonumber(d.resID) or nil
        end
        for _, ins in pairs(AvatarData.GetRoleWear()) do
            local res = resFromIns(ins)
            if res and F.isSuitRes(res) then
                if F.isInjectedRes(res) then injectedRes = res end
                anyRes = anyRes or res
            end
        end
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag and bag.rolewear_list then
            for _, ins in pairs(bag.rolewear_list) do
                local res = resFromIns(ins)
                if res and F.isSuitRes(res) then
                    if F.isInjectedRes(res) then injectedRes = res end
                    anyRes = anyRes or res
                end
            end
        end
    end)
    if injectedRes and injectedRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = injectedRes
        return injectedRes
    end
    if anyRes and anyRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = anyRes
        return anyRes
    end
    LOBBY.outfitResolved = true
    LOBBY.cachedOutfit = nil
    return nil
end

function F.rememberLobbyOutfitRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 or not F.isSuitRes(resID) then return end
    _G.AddOutfitLastLobbyOutfitRes = resID
    F.invalidateLobbyResolved()
    local cch = F.cache()
    if not cch.outfitRes or cch.outfitRes <= 0 then
        cch.outfitRes = resID
        if F.isInjectedRes(resID) then cch.outfitIns = R.resToIns[resID] end
    end
end

function F.wearPatchKey()
    local outfit = F.resolveLobbyOutfitRes() or 0
    local skin = F.resolveLobbyWeaponSkinRes() or 0
    local openGun = 1
    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        if lds.data and lds.data.OpenGun ~= nil then openGun = lds.data.OpenGun and 1 or 0 end
    end)
    return outfit .. "_" .. skin .. "_" .. openGun
end

function F.syncDepotShowWeaponFlags(depot)
    depot = depot or {}
    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        if lds.data then
            if lds.data.OpenGun ~= nil then depot.weapon = lds.data.OpenGun end
            if lds.data.OpenSocialWeapon ~= nil then depot.social_weapon = lds.data.OpenSocialWeapon end
        end
    end)
    return depot
end

function F.applyInjectedPspace(roleData)
    if not roleData then return end
    roleData.bshow = true
    roleData.pspace_wear_ext = roleData.pspace_wear_ext or {}
    local outfitRes = F.resolveLobbyOutfitRes()
    if outfitRes and outfitRes > 0 then
        roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH] = { outfitRes, 0, 0 }
    end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    if skinRes and skinRes > 0 then
        roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON] = { 0, 0, 0 }
        roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN] = { skinRes, 0, 0 }
        roleData.depot_show_info = roleData.depot_show_info or {}
        if roleData.depot_show_info.weapon == nil then
            roleData.depot_show_info.weapon = true
        end
    end
    roleData.depot_show_info = F.syncDepotShowWeaponFlags(roleData.depot_show_info)
end

function F.patchSelfWearCache(force)
    local key = F.wearPatchKey()
    if not force and SOCIAL.wearPatchKey == key then return false end
    SOCIAL.wearPatchKey = key
    SOCIAL.snapshotKey = nil
    SOCIAL.fullSnapshot = nil

    local myUid = tonumber(DataMgr.roleData.uid)
    if not myUid then return false end

    local changed = false
    pcall(function()
        local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
        local d = BD:GetCacheData(myUid)
        if not d then
            BD:OnHandleMsgDataAndCallback(myUid, F.buildLocalRoleDataForCoupleAvatar())
            return true
        end
        local oldCloth = d.pspace_wear_ext and d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH]
        local oldSkin = d.pspace_wear_ext and d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN]
        F.applyInjectedPspace(d)
        local nc = d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH]
        local ns = d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN]
        if oldCloth ~= nc or oldSkin ~= ns or not d.bshow then changed = true end
    end)
    return force or changed
end

function F.requestSocialAvatarRefresh()
    pcall(function()
        if EventSystem and EVENTTYPE_LOBBY_SOCIAL and EVENTID_SOCIAL_LOBBY_REFRESH_AVATAR then
            EventSystem:postEvent(EVENTTYPE_LOBBY_SOCIAL, EVENTID_SOCIAL_LOBBY_REFRESH_AVATAR)
        end
    end)
end

function F.onSocialWearDirty(forceRefresh)
    SOCIAL.lastHandSkin = nil
    if F.patchSelfWearCache(forceRefresh) then
        F.requestSocialAvatarRefresh()
    end
end

function F.buildLocalRoleDataForCoupleAvatar()
    local key = F.wearPatchKey()
    if SOCIAL.fullSnapshot and SOCIAL.snapshotKey == key then
        return SOCIAL.fullSnapshot
    end
    F.syncWeaponCacheFromLobby()
    local cch = F.cache()
    local ad = DataMgr.avatarData or {}
    local gender = tonumber(ad.gamegender) or 2
    if gender < 1 then gender = 2 end

    local data = {
        uid = DataMgr.roleData.uid,
        gender = gender,
        bshow = true,
        pspace_wear_ext = {
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_HEAD] = { tonumber(ad.headid) or 401993, 0, 0 },
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_HAIR] = { tonumber(ad.hairid) or 40601001, 0, 0 },
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON] = { 0, 0, 0 },
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN] = { 0, 0, 0 },
        },
        depot_show_info = {
            weapon = true, social_weapon = true, idle = true,
            helmet = true, bag = true, vehicle = true, hand = true,
        },
    }

    local outfitRes = F.resolveLobbyOutfitRes()
    if outfitRes and outfitRes > 0 then
        data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH] = { outfitRes, 0, 0 }
    end

    local skinRes = F.resolveLobbyWeaponSkinRes()
    if skinRes and skinRes > 0 then
        data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON][1] = 0
        data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN][1] = skinRes
    end
    data.depot_show_info = F.syncDepotShowWeaponFlags(data.depot_show_info)
    SOCIAL.fullSnapshot = data
    SOCIAL.snapshotKey = F.wearPatchKey()
    return data
end

local _myUidCached
function F.isMyWearData(wearData)
    if not wearData then return false end
    if not _myUidCached then
        pcall(function() _myUidCached = tonumber(DataMgr.roleData.uid) end)
    end
    return _myUidCached and tonumber(wearData.uid) == _myUidCached
end

function F.mergeInjectedWeaponIntoWearData(wearData)
    if not F.isMyWearData(wearData) then return end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    wearData.depot_show_info = F.syncDepotShowWeaponFlags(wearData.depot_show_info)
    if not skinRes or skinRes <= 0 then return end
    wearData.mainWeaponInfo = wearData.mainWeaponInfo or {
        weaponResId = 0, weaponSkinId = 0,
        diyInfo = { diyWeaponId = 0, diyDefaultScheme = false, diyScheme = nil },
    }
    if wearData.mainWeaponInfo.weaponSkinId == skinRes
        and (tonumber(wearData.mainWeaponInfo.weaponResId) or 0) == 0 then
        return
    end
    wearData.mainWeaponInfo.weaponSkinId = skinRes
    wearData.mainWeaponInfo.weaponResId = 0
end

function F.equipSocialHandWeapon(avatar, skinRes)
    if not avatar or not skinRes or skinRes <= 0 then return end
    if SOCIAL.lastHandSkin == skinRes then return end
    SOCIAL.lastHandSkin = skinRes
    pcall(function()
        avatar:PutonEquipment(skinRes, nil, { bIsUse = true })
    end)
end

function F.shouldShowHandWeapon()
    local show = true
    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        if lds.data and lds.data.OpenGun ~= nil then
            show = lds.data.OpenGun ~= false
        end
    end)
    return show
end

function F.mergeInjectedOutfitIntoWearData(wearData)
    if not F.isMyWearData(wearData) then return end
    local outfitRes = F.resolveLobbyOutfitRes()
    if not outfitRes or outfitRes <= 0 then return end
    F.rememberLobbyOutfitRes(outfitRes)
    local AvatarData = require("client.logic.data.AvatarData")
    local converted = AvatarData.ConvertToAvatarCustom({ outfitRes, 0, 0 })
    if not converted then return end
    wearData.WearInfoList = wearData.WearInfoList or {}
    local replaced = false
    for i, e in ipairs(wearData.WearInfoList) do
        if e and e.ItemID and F.isSuitRes(e.ItemID) then
            wearData.WearInfoList[i] = converted
            replaced = true
            break
        end
    end
    if not replaced then
        table.insert(wearData.WearInfoList, converted)
    end
end

function F.mergeInjectedIntoWearData(wearData)
    if not wearData then return end
    F.mergeInjectedWeaponIntoWearData(wearData)
    F.mergeInjectedOutfitIntoWearData(wearData)
end

function F.reapplyLobbyEquipped()
    if not GameStatus or not GameStatus.IsInLobbyOrMainCity or not GameStatus.IsInLobbyOrMainCity() then
        return
    end
    F.syncWeaponCacheFromLobby()
    F.applyPersistSlotsToCache()
    local curPage = F.getLobbyCurPage()

    if ENUM_LobbyPageType and curPage == ENUM_LobbyPageType.Left then
        F.onSocialWearDirty(true)
        return
    end

    local cch = F.cache()
    if cch.outfitIns and F.isInjectedIns(cch.outfitIns) then
        F.putOnOutfit(cch.outfitIns)
    end
    if cch.hatIns and F.isInjectedIns(cch.hatIns) then
        F.putOnHat(cch.hatIns)
    end
    if cch.maskIns and F.isInjectedIns(cch.maskIns) then
        F.putOnRoleWear(cch.maskIns)
    end
    if cch.glassIns and F.isInjectedIns(cch.glassIns) then
        F.putOnRoleWear(cch.glassIns)
    end
    if cch.tshirtIns and F.isInjectedIns(cch.tshirtIns) then
        F.putOnRoleWear(cch.tshirtIns)
    end
    if cch.pantsIns and F.isInjectedIns(cch.pantsIns) then
        F.putOnRoleWear(cch.pantsIns)
    end
    if cch.shoesIns and F.isInjectedIns(cch.shoesIns) then
        F.putOnRoleWear(cch.shoesIns)
    end
    if cch.bagIns and F.isInjectedIns(cch.bagIns) then
        F.putOnRoleWear(cch.bagIns)
    end
    if cch.helmetIns and F.isInjectedIns(cch.helmetIns) then
        F.putOnRoleWear(cch.helmetIns)
    end
    if cch.parachuteIns then
        F.putOnParachute(cch.parachuteIns)
    end
    if cch.gliderIns then
        F.putOnGlider(cch.gliderIns)
    end
    if cch.glovesIns and F.isInjectedIns(cch.glovesIns) then
        F.putOnGloves(cch.glovesIns)
    end

    local mainWid = tonumber(DataMgr.Weapon_ID) or 0
    local w = mainWid > 0 and cch.weapons[mainWid] or nil
    if w and w.resID and w.resID > 0 then
        if w.insID and F.isInjectedIns(w.insID) then
            F.equipWeaponSkin(mainWid, w.insID)
        else
            pcall(function() DataMgr.InitWeaponData(mainWid, w.resID, w.insID or 0) end)
        end
    end

    pcall(function()
        local uid = tostring(DataMgr.roleData.uid)
        local LAM = require("client.logic.avatar.LobbyAvatarManager")
        local TAM = require("client.logic.avatar.logic_team_avatar_manager")
        if w and w.resID and w.resID > 0 and TAM.GetAvatarByUid(uid) then
            LAM.EquipWeapon(uid, { weaponId = mainWid, skinId = w.resID }, nil, true)
        end
    end)

    F.reapplyVehicleSlotsFromConfig(true)
    F.reapplyHallThemeFromConfig(true)
    F.reapplyWeaponsFromConfig()
    pcall(F.applyVehicleSkinsToPC)
end

F.scheduleLobbyReapplyOnce = function()
    if LOBBY.reapplyDone or LOBBY.reapplyScheduled then return end
    LOBBY.reapplyScheduled = true
    F.later(2.0, function()
        LOBBY.reapplyScheduled = false
        if LOBBY.reapplyDone then return end
        LOBBY.reapplyDone = true
        F.reapplyLobbyEquipped()
    end)
end

function F.hookLobbySwipePersistence()
    if _G.AddOutfitLobbySwipeHooked then return end
    _G.AddOutfitLobbySwipeHooked = true
    pcall(function()
        local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
        local oRsp = BD.on_get_avatar_show_rsp
        BD.on_get_avatar_show_rsp = function(self, res, target_uid, data)
            oRsp(self, res, target_uid, data)
                if tonumber(target_uid) == tonumber(DataMgr.roleData.uid) then
                F.patchSelfWearCache(true)
                SOCIAL.forceAvatarRedraw = true
                SOCIAL.lastHandSkin = nil
                if ENUM_LobbyPageType and F.getLobbyCurPage() == ENUM_LobbyPageType.Left then
                    F.requestSocialAvatarRefresh()
                end
            end
        end
    end)

    pcall(function()
        local AC = require("client.slua.logic.avatar.avatar_common")
        local oGetWear = AC.GetWearDataFromRoleData
        AC.GetWearDataFromRoleData = function(roleData)
            local wearData = oGetWear(roleData)
            if wearData and roleData and tonumber(roleData.uid) == tonumber(DataMgr.roleData.uid)
                and F.isLobbyLeftPage() then
                F.mergeInjectedIntoWearData(wearData)
            end
            return wearData
        end
        local oUp = AC.UpdateAvatar
        AC.UpdateAvatar = function(avatar, wearData, isShowWeapon, isShowHelmet, isShowBag)
            if F.isMyWearData(wearData) and F.isLobbyLeftPage() then
                F.mergeInjectedIntoWearData(wearData)
            end
            local showGun = isShowWeapon and F.shouldShowHandWeapon()
            if wearData and wearData.depot_show_info then
                showGun = showGun and wearData.depot_show_info.weapon ~= false
            end
            if F.isMyWearData(wearData) and F.isLobbyLeftPage() then
                for _, e in ipairs(wearData.WearInfoList or {}) do
                    if e and e.ItemID and F.isInjectedRes(e.ItemID) and F.isSuitRes(e.ItemID) then
                        F.rememberLobbyOutfitRes(e.ItemID)
                        break
                    end
                end
            end
            local ret = oUp(avatar, wearData, showGun, isShowHelmet, isShowBag)
            if showGun and F.isMyWearData(wearData) and avatar and F.isLobbyLeftPage() then
                local skin = tonumber(wearData.mainWeaponInfo and wearData.mainWeaponInfo.weaponSkinId) or 0
                if skin <= 0 then skin = F.resolveLobbyWeaponSkinRes() or 0 end
                if skin > 0 then F.equipSocialHandWeapon(avatar, skin) end
            end
            return ret
        end
    end)

    pcall(function()
        local CA = require("client.logic.avatar.CoupleAvatar")
        local Cfg = require("client.slua.logic.lobby.Left.CoupleAvatarConfig")
        local oMulti = CA._UpdateMultiAvatar
        if oMulti then
            CA._UpdateMultiAvatar = function(self, avatar, avatarType)
                local isSelf = avatarType == Cfg.AvatarType.Self
                    and self.SelfUID and tostring(self.SelfUID) == tostring(DataMgr.roleData.uid)
                if isSelf and F.isLobbyLeftPage() then
                    pcall(function()
                        local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
                        local d = BD:GetCacheData(tonumber(self.SelfUID))
                        if d then F.applyInjectedPspace(d) end
                    end)
                    if SOCIAL.forceAvatarRedraw then
                        self.CompareDataCache[avatarType] = nil
                        SOCIAL.forceAvatarRedraw = nil
                    end
                end
                oMulti(self, avatar, avatarType)
                if isSelf and F.isLobbyLeftPage() and self.isShowWeapon ~= false and F.shouldShowHandWeapon() then
                    local skin = F.resolveLobbyWeaponSkinRes()
                    if skin and skin > 0 then F.equipSocialHandWeapon(avatar, skin) end
                end
            end
        end
        local oHideCheck = CA.CheckSelfIsHideAvatar
        CA.CheckSelfIsHideAvatar = function(self, nSelfUId, tRoleData)
            if F.isLobbyLeftPage() and tostring(nSelfUId) == tostring(DataMgr.roleData.uid) then
                return false
            end
            return oHideCheck(self, nSelfUId, tRoleData)
        end

        local oUpdate = CA.Update
        CA.Update = function(self)
            if not F.isLobbyLeftPage() then
                return oUpdate(self)
            end
            local isSelf = self.SelfUID and tostring(self.SelfUID) == tostring(DataMgr.roleData.uid)
            local oHide = CA.HideAvatars
            if isSelf then
                CA.HideAvatars = function() end
            end
            local ok, err = pcall(oUpdate, self)
            CA.HideAvatars = oHide
        end

        local oRecv = CA.OnReceiveData
        CA.OnReceiveData = function(self, uid, data)
            if F.isLobbyLeftPage() and uid == self.SelfUID and tostring(uid) == tostring(DataMgr.roleData.uid) then
                if data then
                    F.applyInjectedPspace(data)
                else
                    data = F.buildLocalRoleDataForCoupleAvatar()
                end
            end
            return oRecv(self, uid, data)
        end
    end)

    pcall(function()
        if not EventSystem or not EventSystem.registEvent then return end
        if EVENTTYPE_LOBBY and EVENTID_SWITCHTO_PAGE_START then
            EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_SWITCHTO_PAGE_START, function(_, _, toPage)
                if ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Left then
                    F.syncWeaponCacheFromLobby()
                    SOCIAL.lastHandSkin = nil
                    local o = F.resolveLobbyOutfitRes()
                    if o then F.rememberLobbyOutfitRes(o) end
                    F.patchSelfWearCache(true)
                    SOCIAL.forceAvatarRedraw = true
                end
            end)
        end
        if EVENTTYPE_LOBBY and EVENTID_SWITCHTO_PAGE_END then
            EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_SWITCHTO_PAGE_END, function(_, _, _, toPage)
                if ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Left then
                    F.syncWeaponCacheFromLobby()
                    SOCIAL.lastHandSkin = nil
                    F.socialDebounce(0.45, function()
                        F.onSocialWearDirty(true)
                    end)
                elseif ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Mid then
                    SOCIAL.wearPatchKey = nil
                    F.invalidateLobbyResolved()
                    if not LOBBY.reapplyDone then
                        F.socialDebounce(0.5, F.scheduleLobbyReapplyOnce)
                    end
                end
            end)
        end
        if EVENTTYPE_LOBBY_SOCIAL and EVENTID_GOT_SOCIAL_LOBBY_SHOW_DATA then
            EventSystem:registEvent(EVENTTYPE_LOBBY_SOCIAL, EVENTID_GOT_SOCIAL_LOBBY_SHOW_DATA, function(_, _, nUId)
                if tonumber(nUId) == tonumber(DataMgr.roleData.uid) then
                    F.socialDebounce(0.2, function() F.patchSelfWearCache(false) end)
                end
            end)
        end
        if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
            EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, function()
                SOCIAL.wearPatchKey = nil
                SOCIAL.snapshotKey = nil
                F.syncWeaponCacheFromLobby()
                
                local curPage = ENUM_LobbyPageType and F.getLobbyCurPage()
                if curPage == ENUM_LobbyPageType.Left then
                    F.socialDebounce(0.25, function() F.onSocialWearDirty(true) end)
                end
                
                -- [FIX LỖI VIP] Tự động đắp lại Skin Mod khi game có dấu hiệu update súng ở sảnh
                F.socialDebounce(0.3, function()
                    if F.reapplyLobbyEquipped then F.reapplyLobbyEquipped() end
                end)
            end)
        end
    end)

    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        local oSwitch = lds.SwitchGun
        lds.SwitchGun = function(...)
            local r = oSwitch(...)
            SOCIAL.wearPatchKey = nil
            
            local curPage = ENUM_LobbyPageType and F.getLobbyCurPage()
            if curPage == ENUM_LobbyPageType.Left then
                F.socialDebounce(0.2, function() F.onSocialWearDirty(true) end)
            end
            
            -- [FIX LỖI VIP] Khi Click vào ô vũ khí ở Sảnh, đợi game đổi súng gốc xong thì 0.3s sau đắp skin Mod lên lại
            F.socialDebounce(0.3, function()
                if F.reapplyLobbyEquipped then F.reapplyLobbyEquipped() end
            end)
            
            return r
        end
    end)
end

function F.hookDepotInit()
    pcall(function()
        local WDE = require("client.slua.logic.wardrobe.WardrobeDataEntity")
        if WDE._AddOutfitInitHooked then return end
        WDE._AddOutfitInitHooked = true
        local orig = WDE.InitData
        WDE.InitData = function(self, pkg)
            orig(self, pkg)
            _G.AddOutfitUnexpireDone = false
            pcall(F.hookNotice)
            pcall(function()
                if F.injectAll(self) then
                    F.scheduleInjectRefresh()
                    LOBBY.reapplyDone = false
                    LOBBY.reapplyScheduled = false
                    F.scheduleLobbyReapplyOnce()
                end
            end)
        end
    end)
end

function F.hookWardrobeData()
    pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        if wd._AddOutfitDataHooked then return end
        wd._AddOutfitDataHooked = true
        local function wrapGet(name)
            local o = wd[name]
            if not o then return end
            wd[name] = function(self, insID, ...)
                insID = tonumber(insID)
                local r
                if F.isInjectedIns(insID) then
                    local e = F.getEntity()
                    if e then r = e:GetDataByInsID(insID) end
                else
                    r = o(self, insID, ...)
                end
                if r then
                    local rid = tonumber(r.resID or r.res_id)
                    if F.isInjectedIns(insID) or F.isInjectedRes(rid) or (_G.AddOutfitRevived and rid and _G.AddOutfitRevived[rid]) then
                        r.expire_ts = 0
                        r.expireTS = 0
                        r.valid_hours = 0
                    end
                end
                return r
            end
        end
        wrapGet("GetHallDepotItemDataByInsID")
        wrapGet("GetValidHallDepotItemDataByInsID")
        wrapGet("GetHallDepotItemDataByResID")
        wrapGet("GetValidHallDepotItemDataByResID")
        local function wrapBool(name)
            local o = wd[name]
            if not o then return end
            wd[name] = function(self, id, ...)
                if F.isInjectedRes(tonumber(id)) or F.isInjectedIns(tonumber(id)) then return true end
                return o(self, id, ...)
            end
        end
        wrapBool("HasItem")
        wrapBool("HasValidItem")
        wrapBool("CheckHasPermanentItem")
        wrapBool("IsValidItem")
        wrapBool("CheckItemValid")
        for _, expFn in ipairs({"IsItemExpired", "CheckItemExpired", "IsExpired"}) do
            local oe = wd[expFn]
            if oe then
                wd[expFn] = function(self, id, ...)
                    local nid = tonumber(id)
                    if nid and (F.isInjectedRes(nid) or F.isInjectedIns(nid) or (_G.AddOutfitRevived and _G.AddOutfitRevived[nid])) then
                        return false
                    end
                    return oe(self, id, ...)
                end
            end
        end
    end)
end

function F.hookPageFilter()
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        if wl._AddOutfitPageFilterHooked then return end
        wl._AddOutfitPageFilterHooked = true
        local o1 = wl.IsValidCurrentPageItem
        wl.IsValidCurrentPageItem = function(self, mainTab, subTab, v, t)
            if v and F.isInjectedRes(v.resID) then
                local itemTab = tonumber(v.subTabType) or F.wardrobeTab(v.resID)
                if itemTab and itemTab == subTab then
                    if mainTab == PAGE_AVATAR or mainTab == PAGE_VEHICLE then return true end
                    if mainTab == PAGE_PARACHUTE and F.isHallThemeRes(v.resID) then return true end
                end
            end
            return o1(self, mainTab, subTab, v, t)
        end
        local o2 = wl.IsCanUse
        wl.IsCanUse = function(self, resId)
            if F.isInjectedRes(resId) then return true end
            return o2(self, resId)
        end
        local o3 = wl.IsCharacterUse
        wl.IsCharacterUse = function(self, resId)
            if F.isInjectedRes(resId) then return true end
            return o3(self, resId)
        end
        local o4 = wl.GetWardrobeInsIdByResId
        wl.GetWardrobeInsIdByResId = function(self, resid)
            resid = tonumber(resid)
            if F.isInjectedRes(resid) then return R.resToIns[resid] end
            return o4(self, resid)
        end
    end)
end

function F.hookArmory()
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        if Arm._AddOutfitArmoryHooked then return end
        Arm._AddOutfitArmoryHooked = true
        local oa = Arm.get_weapon_skin_list_rsp
        Arm.get_weapon_skin_list_rsp = function(a, b, c, d)
            oa(a, b, c, d)
            F.mergeInjectedArmorySkins()
        end
        local oi = Arm.install_weapon_skin
        Arm.install_weapon_skin = function(cd, wid, ins)
            ins = tonumber(ins)
            if F.isWeaponSkinIns(ins) then
                wid = tonumber(F.weaponIdFromSkin(R.insToRes[ins]) or wid)
                F.equipWeaponSkin(wid, ins)
                return
            end
            return oi(cd, wid, ins)
        end
    end)
    pcall(function()
        local AH = require("client.network.Protocol.ArmoryHandler")
        if AH._AddOutfitArmorySendHooked then return end
        AH._AddOutfitArmorySendHooked = true
        local o = AH.send_install_weapon_skin
        AH.send_install_weapon_skin = function(cd, wid, ins)
            ins = tonumber(ins)
            if F.isWeaponSkinIns(ins) then
                wid = tonumber(F.weaponIdFromSkin(R.insToRes[ins]) or wid)
                F.equipWeaponSkin(wid, ins)
                return
            end
            return o(cd, wid, ins)
        end
    end)
end

function F.hookGunSkinId()
    pcall(function()
        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
        if wgl._AddOutfitGunSkinHooked then return end
        wgl._AddOutfitGunSkinHooked = true
        local o = wgl.GetSkinIdByWeaponID
        wgl.GetSkinIdByWeaponID = function(self, wid)
            local c = F.cache()
            local w = c.weapons[wid]
            if w and F.isWeaponSkinIns(w.insID) then return w.insID end
            local Arm = require("client.logic.armory.logic_armory")
            if Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[wid] then
                local sid = Arm.rsp_list.install_list[wid].skin_id
                if sid and F.isWeaponSkinIns(sid) then return sid end
            end
            return o(self, wid)
        end
    end)
end

function F.hookPutOn()
    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        if WRH._AddOutfitPutOnHooked then return end
        WRH._AddOutfitPutOnHooked = true
        local o = WRH.send_depot_put_on_req
        WRH.send_depot_put_on_req = function(insID, extra)
            insID = tonumber(insID)
            if F.tryLocalWearByIns(insID) then return end
            return o(insID, extra)
        end
    end)
end

function F.hookPutDown()
    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        if WRH._AddOutfitPutDownHooked then return end
        WRH._AddOutfitPutDownHooked = true
        local o = WRH.send_depot_put_down_req
        WRH.send_depot_put_down_req = function(insID)
            if F.isInjectedIns(tonumber(insID)) then
                F.takeOffInjected(insID)
                return
            end
            return o(insID)
        end
        local ob = WRH.send_depot_batch_put_down_req
        WRH.send_depot_batch_put_down_req = function(instid_list)
            local rest = {}
            for _, id in ipairs(instid_list or {}) do
                if F.isInjectedIns(tonumber(id)) then
                    F.takeOffInjected(id)
                else
                    rest[#rest + 1] = id
                end
            end
            if #rest > 0 then return ob(rest) end
        end
    end)
end

function F.hookVehicleSwitchEffect()
    if _G.AddOutfitVehSwitchHooked then return end
    pcall(function()
        local VAC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleAvatarComponent")
        local impl = VAC and VAC.__inner_impl
        if not impl or impl._AddOutfitVehSwitchHooked then return end
        impl._AddOutfitVehSwitchHooked = true

        if not _G.AddOutfitVehOrigCanSwitch then
            _G.AddOutfitVehOrigCanSwitch = impl.CheckCanPlaySkinSwitchEffect
        end
        impl.CheckCanPlaySkinSwitchEffect = function(self, curVehicleId, lastVehicleId)
            if self.IsLobbyActor and self:IsLobbyActor() then return false end
            if not F.isInRealMatch() then return false end
            return true
        end

        if not _G.AddOutfitVehOrigShowSwitch then
            _G.AddOutfitVehOrigShowSwitch = impl.ShowVehicleSwitchEffect
        end
        impl.ShowVehicleSwitchEffect = function(self)
            if self.IsLobbyActor and self:IsLobbyActor() then return false end
            if not F.isInRealMatch() then return false end
            if not self.curSwitchEffectId or self.curSwitchEffectId <= 0 then
                self.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
            end
            local vehicleActor = self:GetOwner()
            if not slua.isValid(vehicleActor) then return false end
            if self.uSwitchEffectActor then
                self:StopSkinSwitchEffect()
                pcall(function() self.uSwitchEffectActor:K2_DestroyActor() end)
                self.uSwitchEffectActor = nil
            end
            if not self.lastEquipedAvatarId or self.lastEquipedAvatarId <= 0 then
                local defId = 0
                pcall(function() defId = self:GetDefaultAvatarID() or 0 end)
                self.lastEquipedAvatarId = vehicleActor.ClientUsedAvatarID or defId or 0
            end
            local currentAvatarID = vehicleActor.ClientUsedAvatarID or self.lastEquipedAvatarId or 0
            local bIsLobbyActor = self:IsLobbyActor()
            local world = slua_GameFrontendHUD:GetWorld()
            local VehiclePlateLicenseUtil = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
            local SkinSwitchEffectActorPath = VehiclePlateLicenseUtil.GetSwitchEffectActorPath()
            local BP_DissolveVehicleClass = import(SkinSwitchEffectActorPath)
            self.uSwitchEffectActor = world:SpawnActor(BP_DissolveVehicleClass, nil, nil, nil)
            if not slua.isValid(self.uSwitchEffectActor) then
                self.uSwitchEffectActor = nil
                return false
            end
            self.uSwitchEffectActor:K2_AttachToActor(vehicleActor, "None", 1, 1, 1, false)
            self.uSwitchEffectActor:K2_SetActorRelativeLocation(FVector(0, 0, 0), false, nil, false)
            self.uSwitchEffectActor:K2_SetActorRelativeRotation(FRotator(0, 0, 0), false, nil, false)
            pcall(function() self:HideParticles() end)
            self:ChangeFakeSwitchVehicleAvatar(self.uSwitchEffectActor.Mesh, self.lastEquipedAvatarId)
            self.uSwitchEffectActor:SetAnimInsAndAnimState(self.uOldVehicleMeshAnimClass, vehicleActor)
            self.uSwitchEffectActor:StartVehicleSwitchEffect(
                vehicleActor, self.curSwitchEffectId, self.lastEquipedAvatarId, currentAvatarID, bIsLobbyActor)
            self.uOldVehicleMeshAnimClass = nil
            return true
        end

        if not _G.AddOutfitVehOrigBeginPlay then
            _G.AddOutfitVehOrigBeginPlay = impl.ReceiveBeginPlay
        end
        local oBegin = _G.AddOutfitVehOrigBeginPlay
        impl.ReceiveBeginPlay = function(self)
            oBegin(self)
            pcall(function()
                if self.uSwitchEffectActor then
                    self:StopSkinSwitchEffect()
                    pcall(function() self.uSwitchEffectActor:K2_DestroyActor() end)
                    self.uSwitchEffectActor = nil
                end
                self.lastEquipedAvatarId = 0
                if self.IsLobbyActor and self:IsLobbyActor() then
                    self.curSwitchEffectId = 0
                elseif F.isInRealMatch() then
                    self.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
                else
                    self.curSwitchEffectId = 0
                end
            end)
        end

        if impl.LuaIsAssetsAlreadyAvailable and not _G.AddOutfitVehOrigAssets then
            _G.AddOutfitVehOrigAssets = impl.LuaIsAssetsAlreadyAvailable
            impl.LuaIsAssetsAlreadyAvailable = function(self, avatarId)
                if F.isVehicleSkinAllowed(tonumber(avatarId)) then return true end
                return _G.AddOutfitVehOrigAssets(self, avatarId)
            end
        end

        _G.AddOutfitVehSwitchHooked = true
    end)
end

function F.hookVehicleChassisLight()
    if _G.AddOutfitVehChassisHooked then return end
    pcall(function()
        local LIC = require("GameLua.Activity.Commercialize.Actor.ActorComponent.BP_VehicleLicenseComponentBase")
        if LIC and LIC.CheckHasVehicleDownloaded and not _G.AddOutfitVehOrigLicDownload then
            _G.AddOutfitVehOrigLicDownload = LIC.CheckHasVehicleDownloaded
            LIC.CheckHasVehicleDownloaded = function(self, itemID)
                local id = tonumber(itemID)
                if F.isVehicleSkinAllowed(id) or F.isChassisLightId(id) then return true end
                return _G.AddOutfitVehOrigLicDownload(self, itemID)
            end
        end
    end)
    pcall(function()
        local LVF = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.LogicVehicleExtendedFeature)
        if not LVF or LVF._AddOutfitChassisHooked then return end
        LVF._AddOutfitChassisHooked = true

        if not _G.AddOutfitVehOrigGetFeature then
            _G.AddOutfitVehOrigGetFeature = LVF.CheckHasGetFeatureItem
        end
        LVF.CheckHasGetFeatureItem = function(self, featureId)
            if F.isChassisLightId(featureId) then return true end
            return _G.AddOutfitVehOrigGetFeature(self, featureId)
        end

        if not _G.AddOutfitVehOrigEquippedFeature then
            _G.AddOutfitVehOrigEquippedFeature = LVF.CheckHasEquippedItem
        end
        LVF.CheckHasEquippedItem = function(self, featureId, vehicleId)
            -- [FIX VIP] Bổ sung check điều kiện ModSkin
            if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                if F.isChassisLightId(featureId) then
                    return F.getDesiredChassisLight(vehicleId) == tonumber(featureId)
                end
            end
            return _G.AddOutfitVehOrigEquippedFeature(self, featureId, vehicleId)
        end

        if not _G.AddOutfitVehOrigEquipChassisData then
            _G.AddOutfitVehOrigEquipChassisData = LVF.GetEquipedChassisLightData
        end
        LVF.GetEquipedChassisLightData = function(self, vehicleId, source)
            -- [FIX VIP] Bổ sung check điều kiện ModSkin
            if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                local our = F.getDesiredChassisLight(vehicleId)
                if our then return our end
            end
            return _G.AddOutfitVehOrigEquipChassisData(self, vehicleId, source)
        end

        if not _G.AddOutfitVehOrigChassisLightData then
            _G.AddOutfitVehOrigChassisLightData = LVF.GetVehicleChassisLightData
        end
        LVF.GetVehicleChassisLightData = function(self, uid, vehicleId, position, source)
            -- [FIX VIP] Bổ sung check điều kiện ModSkin
            if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                if uid and DataMgr and DataMgr.roleData and tonumber(uid) == tonumber(DataMgr.roleData.uid) then
                    local our = F.getDesiredChassisLight(vehicleId)
                    if our then return our end
                end
            end
            return _G.AddOutfitVehOrigChassisLightData(self, uid, vehicleId, position, source)
        end

        if not _G.AddOutfitVehOrigPutOnFeature then
            _G.AddOutfitVehOrigPutOnFeature = LVF.PutOnVehicleFeature
        end
        LVF.PutOnVehicleFeature = function(self, featureId, vehicleId)
            featureId = tonumber(featureId)
            vehicleId = tonumber(vehicleId)
            if F.isChassisLightId(featureId) then
                F.saveChassisLight(vehicleId, featureId)
                self.equip_chassis_light = self.equip_chassis_light or {}
                if vehicleId and vehicleId > 0 then
                    self.equip_chassis_light[vehicleId] = featureId
                end
                return
            end
            return _G.AddOutfitVehOrigPutOnFeature(self, featureId, vehicleId)
        end

        if not _G.AddOutfitVehOrigPutOffFeature then
            _G.AddOutfitVehOrigPutOffFeature = LVF.PutOffVehicleFeature
        end
        LVF.PutOffVehicleFeature = function(self, featureId, vehicleId)
            featureId = tonumber(featureId)
            vehicleId = tonumber(vehicleId)
            if F.isChassisLightId(featureId) then
                PERSIST.configChassisLightMap = PERSIST.configChassisLightMap or {}
                if vehicleId and vehicleId > 0 then
                    PERSIST.configChassisLightMap[vehicleId] = nil
                end
                if self.equip_chassis_light and vehicleId then
                    self.equip_chassis_light[vehicleId] = nil
                end
                F.persistMarkDirty()
                return
            end
            return _G.AddOutfitVehOrigPutOffFeature(self, featureId, vehicleId)
        end
    end)
    _G.AddOutfitVehChassisHooked = true
end

function F.hookVehicles()
    F.hookVehicleSwitchEffect()
    F.hookVehicleChassisLight()
    pcall(function()
        local WV = require("client.slua.umg.Wardrobe.subtab_vehicles")
        if not WV or WV._AddOutfitVehClickHooked then return end
        WV._AddOutfitVehClickHooked = true
        local oClick = WV.ClickItem
        WV.ClickItem = function(self, vehicleSkin, bForceUsing)
            if vehicleSkin and F.isInjectedRes(vehicleSkin.res_id) then
                vehicleSkin.expireTS = 0
                vehicleSkin.expire_ts = 0
            end
            return oClick(self, vehicleSkin, bForceUsing)
        end
        local oDrop = WV.OnVehicleSlotDrop
        if oDrop then
            WV.OnVehicleSlotDrop = function(self, DragWidget, Index, DragDropData)
                pcall(function()
                    local ins = DragDropData and DragDropData.ins_id
                    if F.isInjectedIns(tonumber(ins)) then
                        F.ensureInjectedItemAlive(nil, nil, ins)
                    end
                end)
                return oDrop(self, DragWidget, Index, DragDropData)
            end
        end
    end)
    pcall(function()
        local WNH = require("client.network.Protocol.WardrobeNewHandler")
        if WNH._AddOutfitVehicleHooked then return end
        WNH._AddOutfitVehicleHooked = true
        local oMod = WNH.send_depot_modify_combat_vehicle_req
        WNH.send_depot_modify_combat_vehicle_req = function(instid, slot_index, ope_type)
            if F.modifyInjectedVehicleSlot(instid, slot_index, ope_type == true) then return end
            return oMod(instid, slot_index, ope_type)
        end
        local oRsp = WNH.on_depot_modify_combat_vehicle_rsp
        WNH.on_depot_modify_combat_vehicle_rsp = function(err_code, knapsack_vst)
            if err_code == 0 or err_code == NET_OK then
                knapsack_vst = F.mergeInjectedIntoVehicleSlotList(knapsack_vst)
            end
            oRsp(err_code, knapsack_vst)
            if err_code == 0 or err_code == NET_OK then
                F.syncVehicleSlotsToDataMgr()
                F.equipVehicleTypesFromConfig(PERSIST.configVehicleSlots)
                if not (_G.AddOutfitLobbyVeh and _G.AddOutfitLobbyVeh.manual) then
                    pcall(F.applyVehicleSkinsToPC)
                end
                F.persistMarkDirty()
            end
        end
    end)
    pcall(function()
        local gsm = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.golden_suit_module)
        if gsm and gsm.VehicleNeedClothes and not gsm._AddOutfitVehClothesHooked then
            gsm._AddOutfitVehClothesHooked = true
            local o = gsm.VehicleNeedClothes
            gsm.VehicleNeedClothes = function(self, vehicleId)
                vehicleId = tonumber(vehicleId)
                if vehicleId and F.isInjectedRes(vehicleId) then return 0 end
                return o(self, vehicleId)
            end
        end
    end)
    pcall(function()
        local mod = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
        if mod._FillVehicleSkinList then
            if not _G.AddOutfitVehFillOrig then
                _G.AddOutfitVehFillOrig = mod._FillVehicleSkinList
            end
            local o = _G.AddOutfitVehFillOrig
            mod._FillVehicleSkinList = function(self, playerInfo, uPlayerController)
                F.mergeVstIntoPlayerInfo(playerInfo)
                return o(self, playerInfo, uPlayerController)
            end
            mod._AddOutfitFillVehHooked = true
        end
    end)
    pcall(function()
        local classMod = require("GameLua.Mod.BaseMod.Client.InGameUI.VehicleControl.VehicleSkinItem")
        if not classMod or not classMod.__inner_impl then return end
        local impl = classMod.__inner_impl
        if not _G.AddOutfitVehOrigClick then
            _G.AddOutfitVehOrigClick = impl.OnClickSkinButton
        end
        local oClick = _G.AddOutfitVehOrigClick
        impl.OnClickSkinButton = function(self)
            local resID = tonumber(self.resID)
            if resID and resID > 0 then
                if F.matchApplyVehicleSkin(resID) then
                    pcall(function()
                        if EVENTYPE_INGAME_VEHICLE_CONTROL_PANEL and EVENTID_CHANGE_VEHICLESKIN_BUTTON_CLICK then
                            EventSystem:postEvent(EVENTYPE_INGAME_VEHICLE_CONTROL_PANEL, EVENTID_CHANGE_VEHICLESKIN_BUTTON_CLICK)
                        end
                    end)
                end
                return
            end
            return oClick(self)
        end
        if not _G.AddOutfitVehOrigRefresh then
            _G.AddOutfitVehOrigRefresh = impl.OnRefresh
        end
        local oRefresh = _G.AddOutfitVehOrigRefresh
        impl.OnRefresh = function(self, resID, selectIndex)
            oRefresh(self, resID, selectIndex)
            if self.resID and tonumber(self.resID) and tonumber(self.resID) > 0 then
                if F.isResourcesReady(self.resID) then
                    pcall(function()
                        local PufferConst = require("client.slua.logic.download.puffer_const")
                        self.dowloadState = PufferConst.ENUM_DownloadState.Done
                        self.UIRoot.Image_Download:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                        self:SetWidgetVisible(self.UIRoot.Image_Mask, false)
                    end)
                else
                    F.requestResourceDownload(self.resID)
                end
            end
        end
        classMod._AddOutfitSkinClickHooked = true
    end)
    pcall(function()
        local utilMod = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
        if utilMod.CheckHasUnLockFeature and not utilMod._AddOutfitVehPlateHooked then
            utilMod._AddOutfitVehPlateHooked = true
            local orig = utilMod.CheckHasUnLockFeature
            utilMod.CheckHasUnLockFeature = function(ft, uid, itemId)
                local id = tonumber(itemId)
                if F.isVehicleSkinAllowed(id) or F.isChassisLightId(id) then return true end
                return orig(ft, uid, itemId)
            end
        end
    end)
    pcall(function()
        local panelMod = require("GameLua.Mod.BaseMod.Client.InGameUI.VehicleControl.VehicleSkinAndMusicPanel")
        if panelMod and panelMod.__inner_impl and not panelMod._AddOutfitInitSkinHooked then
            panelMod._AddOutfitInitSkinHooked = true
            local o = panelMod.__inner_impl.InitSkinList
            panelMod.__inner_impl.InitSkinList = function(self)
                F.applyVehicleSkinsToPC(F.getPC())
                return o(self)
            end
        end
    end)
    pcall(function()
        local VUC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleUserComponent")
        if not VUC then return end
        if not _G.AddOutfitVehOrigEnter then
            _G.AddOutfitVehOrigEnter = VUC.SendUIMsgWhenEnterVehicleCompleted
        end
        local oEnter = _G.AddOutfitVehOrigEnter
        VUC.SendUIMsgWhenEnterVehicleCompleted = function(self)
            oEnter(self)
            pcall(function()
                if slua.isValid(self.Vehicle) then
                    F.autoApplyVehicleSkinOnEnter(self.Vehicle)
                end
            end)
        end
        VUC._AddOutfitEnterVehHooked = true
    end)
end

function F.hookWeaponWear()
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        local o = HT.IsWeaponWear
        HT.IsWeaponWear = function(insId)
            insId = tonumber(insId)
            if F.isInjectedIns(insId) then
                local c = F.cache()
                local Arm = require("client.logic.armory.logic_armory")
                for wid, w in pairs(c.weapons) do
                    if tonumber(w.insID) == insId then
                        if Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[wid] then
                            return tonumber(Arm.rsp_list.install_list[wid].skin_id) == insId
                        end
                        return true
                    end
                end
            end
            return o(insId)
        end
    end)
end

function F.hookNotice()
    pcall(function()
        local dm = DataMgr
        if not dm then
            for _, p in ipairs({"client.slua.logic.data_mgr", "client.slua.logic.data.data_mgr"}) do
                local ok, mod = pcall(require, p)
                if ok and mod then dm = mod; break end
            end
        end
        if dm and not dm._AddOutfitExpireHooked then
            dm._AddOutfitExpireHooked = true
            local oValid = dm.IsValidTime
            dm.IsValidTime = function(arg1, arg2)
                local expireTS = (type(arg1) == "table" and arg2 ~= nil) and arg2 or arg1
                if expireTS == nil or tonumber(expireTS) == 0 then return true end
                if oValid then
                    local ok, res = pcall(oValid, arg1, arg2)
                    if ok and res then return true end
                end
                local inMatch = false
                pcall(function()
                    inMatch = GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
                end)
                if not inMatch then return true end
                return false
            end
            for _, expFn in ipairs({"IsItemExpired", "CheckIsExpired"}) do
                if type(dm[expFn]) == "function" then
                    local oExp = dm[expFn]
                    dm[expFn] = function(...)
                        local inMatch = false
                        pcall(function()
                            inMatch = GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
                        end)
                        if not inMatch and _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                            return false
                        end
                        return oExp(...)
                    end
                end
            end
        end
        if type(ShowNotice) == "function" and not _G._AddOutfitShowNoticeHooked then
            _G._AddOutfitShowNoticeHooked = true
            local oShowNotice = ShowNotice
            ShowNotice = function(msg, ...)
                if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false and type(msg) == "string" then
                    local low = msg:lower()
                    if low:find("exclusive item has expired", 1, true) or low:find("item has expired", 1, true) then
                        return
                    end
                end
                return oShowNotice(msg, ...)
            end
        end
    end)
end

function F.wrapWardrobeClick(classMod, key)
    if not classMod or not classMod[key] or classMod["_AddOutfitWrap_" .. key] then return end
    classMod["_AddOutfitWrap_" .. key] = true
    local orig = classMod[key]
    classMod[key] = function(self, widget, index, ...)
        local itemData = nil
        if type(widget) == "table" and (widget.res_id or widget.resID or widget.ins_id or widget.insID) then
            itemData = widget
        elseif index ~= nil and self and self.LoopScrollGrid_Normal and self.LoopScrollGrid_Normal.GetItemData then
            pcall(function() itemData = self.LoopScrollGrid_Normal:GetItemData(index) end)
        end
        if itemData then
            local ins = itemData.ins_id or itemData.insID
            local res = itemData.res_id or itemData.resID
            F.clearItemExpire(itemData, ins, res)
            F.ensureDepotItemValid(ins, res)
        end
        return orig(self, widget, index, ...)
    end
end

function F.hookWardrobeWearClicks()
    if _G.AddOutfitWearClickHooked then return end
    _G.AddOutfitWearClickHooked = true
    F.hookNotice()
    pcall(function()
        local avatarClass = require("client.slua.umg.Wardrobe.subtab_avatar")
        F.wrapWardrobeClick(avatarClass, "OnClickItem")
        F.wrapWardrobeClick(avatarClass, "ClickAvatarItem")
    end)
    pcall(function()
        local suitClass = require("client.slua.umg.Wardrobe.subtab_suit")
        F.wrapWardrobeClick(suitClass, "OnClickItem")
        F.wrapWardrobeClick(suitClass, "ClickItem")
    end)
    pcall(function()
        local bagClass = require("client.slua.umg.Wardrobe.subtab_bag")
        F.wrapWardrobeClick(bagClass, "OnClickItem")
        F.wrapWardrobeClick(bagClass, "ClickItem")
    end)
end

function F.hookAvatarValid()
    pcall(function()
        local path = "GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent"
        local comp = require(path)
        if comp and comp.CheckItemValid then
            local o = comp.CheckItemValid
            comp.CheckItemValid = function(self, resID)
                if F.isInjectedRes(resID) then return true end
                return o(self, resID)
            end
        end
    end)
end

function F.isInRealMatch()
    local ok, r = pcall(function()
        return GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
    end)
    return ok and r == true
end

function F.getLocalChar()
    local ok, GD = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if not ok or not GD then return nil end
    local char = GD.GetPlayerCharacter()
    if char and slua.isValid(char) then return char end
    return nil
end

function F.getWAC(char)
    local w = char and char.GetCurrentWeapon and char:GetCurrentWeapon()
    if slua.isValid(w) and slua.isValid(w.WeaponAvatarComponent) then
        return w.WeaponAvatarComponent
    end
    return nil
end

function F.notify(msg)
    return
end

function F.getDesiredOutfit()
    if MATCH_CONFIG.outfitRes and MATCH_CONFIG.outfitRes > 0 then
        return MATCH_CONFIG.outfitRes
    end
    local wornSuitRes
    pcall(function()
        local _, res = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.isSuitRes(r) end)
        wornSuitRes = tonumber(res)
    end)
    if wornSuitRes and wornSuitRes > 0 then return wornSuitRes end
    local tshirtWorn = false
    pcall(function()
        local ins = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.isTshirtRes(r) end)
        tshirtWorn = ins ~= nil
    end)
    if tshirtWorn then return nil end
    F.syncBodyCacheFromLobby()
    local c = F.cache()
    return c.outfitRes
end

function F.matchApplyOutfit(char)
    local outfitRes = F.getDesiredOutfit()
    if not outfitRes then return true end
    if not F.isResourcesReady(outfitRes) then
        F.requestResourceDownload(outfitRes)
        return false
    end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end
    local ok = F.setMakeSkin(comp, outfitRes, F.CUST_SLOT.ClothesEquipemtSlot, { allowPutOn = true })
    return ok
end

function F.getDesiredHat()
    if MATCH_CONFIG.hatRes and tonumber(MATCH_CONFIG.hatRes) > 0 then
        return tonumber(MATCH_CONFIG.hatRes)
    end
    F.syncHatCacheFromLobby()
    local h = F.cache().hatRes
    if h and tonumber(h) > 0 then return tonumber(h) end
    return tonumber(_G.AddOutfitLastLobbyHatRes) or nil
end

function F.ensureSkinDownload(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return end
    _G.skinIdCache = _G.skinIdCache or {}
    if not _G.skinIdCache[resID] then
        F.requestResourceDownload(resID)
        _G.skinIdCache[resID] = true
    end
end

function F.syncGlobalWearSkins()
    _G.CustSlotType = F.CUST_SLOT
    _G.skinIdCache = _G.skinIdCache or {}
    _G.HatSkin = tonumber(F.getDesiredHat()) or 0
    local outfit = F.getDesiredOutfit()
    _G.SuitSkin = tonumber(outfit)
        or tonumber(F.getDesiredWear("tshirtRes", "tshirtRes", "AddOutfitLastLobbyTshirtRes", F.syncBodyCacheFromLobby))
        or 0
    _G.PantsSkin = tonumber(F.getDesiredWear("pantsRes", "pantsRes", "AddOutfitLastLobbyPantsRes", F.syncBodyCacheFromLobby)) or 0
    _G.ShoesSkin = tonumber(F.getDesiredWear("shoesRes", "shoesRes", "AddOutfitLastLobbyShoesRes", F.syncBodyCacheFromLobby)) or 0
    _G.GlovesSkin = tonumber(F.getDesiredWear("glovesRes", "glovesRes", "AddOutfitLastLobbyGlovesRes", F.syncBodyCacheFromLobby)) or 0
    _G.MaskSkin = tonumber(F.getDesiredMask()) or 0
    _G.GlassSkin = tonumber(F.getDesiredGlass()) or 0
    _G.GliderSkin = tonumber(F.getDesiredGliderRes()) or 0
    _G.ParachuteSkin = tonumber(F.getDesiredParachuteRes()) or 0
end

function F.setMakeSkinAtIndex(comp, applyIdx, resID, slotID)
    resID = tonumber(resID)
    slotID = tonumber(slotID)
    applyIdx = tonumber(applyIdx)
    if not comp or not slua.isValid(comp) or not resID or resID <= 0 or not slotID or applyIdx == nil then
        return false
    end
    local changed = false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local equipment = applyData:Get(applyIdx)
        if equipment and equipment.SlotID == slotID then
            local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
            if cur ~= resID then
                F.ensureSkinDownload(resID)
                equipment.ItemId = resID
                if equipment.ItemID ~= nil then equipment.ItemID = resID end
                applyData:Set(applyIdx, equipment)
                changed = true
            end
        end
    end)
    return changed
end

function F.applySlotSkinBatch(comp, entries, opts)
    opts = opts or {}
    if not comp or not slua.isValid(comp) or not entries then return false end
    local changed, anyOk = false, false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local num = applyData:Num()
        for _, e in ipairs(entries) do
            local itemId, slotId = tonumber(e[1]), tonumber(e[2])
            if itemId and itemId > 0 and slotId then
                F.ensureSkinDownload(itemId)
                for i = 0, num - 1 do
                    local equipment = applyData:Get(i)
                    if equipment and equipment.SlotID == slotId then
                        local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                        if cur == itemId then
                            anyOk = true
                        elseif cur ~= itemId then
                            equipment.ItemId = itemId
                            if equipment.ItemID ~= nil then equipment.ItemID = itemId end
                            applyData:Set(i, equipment)
                            changed = true
                            anyOk = true
                        end
                        break
                    end
                end
            end
        end
        if (changed or opts.forceRep) and comp.OnRep_BodySlotStateChanged then
            comp:OnRep_BodySlotStateChanged()
        end
    end)
    return anyOk or changed
end

function F.setMakeSkin(comp, resID, slotID, opts)
    opts = opts or {}
    slotID, resID = tonumber(slotID), tonumber(resID)
    if not comp or not slua.isValid(comp) or not slotID or not resID or resID <= 0 then return false end
    local changed = false
    local already = false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local num = applyData:Num()
        for i = 0, num - 1 do
            local equipment = applyData:Get(i)
            if equipment and equipment.SlotID == slotID then
                local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                if cur == resID then
                    already = true
                elseif cur ~= resID then
                    F.ensureSkinDownload(resID)
                    equipment.ItemId = resID
                    if equipment.ItemID ~= nil then equipment.ItemID = resID end
                    applyData:Set(i, equipment)
                    changed = true
                end
                break
            end
        end
        if changed and not opts.skipRep and comp.OnRep_BodySlotStateChanged then
            comp:OnRep_BodySlotStateChanged()
        end
        if opts.inAir and comp.PutOnCustomEquipmentByID then
            comp:PutOnCustomEquipmentByID(resID)
        end
    end)
    if already or changed then return true end
    if opts.allowPutOn and comp.PutOnCustomEquipmentByID then
        pcall(function() comp:PutOnCustomEquipmentByID(resID) end)
        return true
    end
    return false
end
F.setSlotSkin = F.setMakeSkin

_G.setMakeSkin = function(applyIdx, itemId, applyEquipSlot)
    local char = F.getLocalChar()
    if not char then return end
    local comp = F.getAvatarComp2(char)
    if not comp then return end
    if F.setMakeSkinAtIndex(comp, applyIdx, itemId, applyEquipSlot) then
        pcall(function()
            if comp.OnRep_BodySlotStateChanged then comp:OnRep_BodySlotStateChanged() end
        end)
    end
end

function F.patchWearNetAvatar(comp, resID, slotName, noForceShow)
    if not comp or not slua.isValid(comp) or not resID or resID <= 0 or not slotName then return false end
    local ok = false
    pcall(function()
        local EAvatarSlotType = import("EAvatarSlotType")
        local ESyncOperation = import("ESyncOperation")
        local slot = EAvatarSlotType[slotName]
        if not slot then return end
        local sync = comp.GetSlotSyncData and comp:GetSlotSyncData(slot)
        if sync then
            sync.ItemID = resID
            if sync.FakeItemID ~= nil then sync.FakeItemID = resID end
            sync.OperationType = ESyncOperation.PutOn
            if comp.ChangeSlotSyncData then
                comp:ChangeSlotSyncData(sync)
                ok = true
            end
        end
        if not noForceShow and comp.SetAvatarVisibility then
            comp:SetAvatarVisibility(slot, true, true)
        end
    end)
    return ok
end

function F.patchHatNetAvatar(comp, hatRes)
    return F.patchWearNetAvatar(comp, hatRes, "EAvatarSlotType_HatEquipemtSlot")
end

function F.matchApplyWearItem(char, resID, slotID, label, opts)
    if not resID or resID <= 0 then return true end
    slotID = slotID or F.resToCustSlot(resID)
    if not slotID then return false end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end
    opts = opts or {}
    opts.allowPutOn = true
    local ok = F.setMakeSkin(comp, resID, slotID, opts)
    return ok
end

function F.getDesiredMask()
    if MATCH_CONFIG.maskRes and tonumber(MATCH_CONFIG.maskRes) > 0 then
        return tonumber(MATCH_CONFIG.maskRes)
    end
    F.syncFaceCacheFromLobby()
    local m = F.cache().maskRes
    if m and tonumber(m) > 0 then return tonumber(m) end
    return tonumber(_G.AddOutfitLastLobbyMaskRes) or nil
end

function F.getDesiredGlass()
    if MATCH_CONFIG.glassRes and tonumber(MATCH_CONFIG.glassRes) > 0 then
        return tonumber(MATCH_CONFIG.glassRes)
    end
    F.syncFaceCacheFromLobby()
    local g = F.cache().glassRes
    if g and tonumber(g) > 0 then return tonumber(g) end
    return tonumber(_G.AddOutfitLastLobbyGlassRes) or nil
end

function F.matchApplyFaceWear(char)
    local maskRes = F.getDesiredMask()
    local glassRes = F.getDesiredGlass()
    if (not maskRes or maskRes <= 0) and (not glassRes or glassRes <= 0) then
        return true
    end
    char = char or F.getLocalChar()
    if not char then return false end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end

    local ok = false
    pcall(function()
        local EAvatarSlotType = import("EAvatarSlotType")
        local ESyncOperation = import("ESyncOperation")
        local net = comp.NetAvatarData
        local applyData = net and net.SlotSyncData

        local function forceApplySlot(resID, slotID, slotNameStr)
            if not resID or resID <= 0 then return end
            
            local slotEnum = EAvatarSlotType and EAvatarSlotType[slotNameStr]
            local needRep = false
            
            -- 1. GHI ĐÈ DATA MẠNG (Chống lỗi không đồng bộ)
            if applyData and slua.isValid(applyData) then
                local found = false
                for i = 0, applyData:Num() - 1 do
                    local equipment = applyData:Get(i)
                    if equipment and equipment.SlotID == slotID then
                        found = true
                        local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                        if cur ~= resID then
                            F.ensureSkinDownload(resID)
                            equipment.ItemId = resID
                            if equipment.ItemID ~= nil then equipment.ItemID = resID end
                            if equipment.FakeItemID ~= nil then equipment.FakeItemID = resID end
                            applyData:Set(i, equipment)
                            needRep = true
                        end
                        break
                    end
                end
                
                if not found then
                    F.ensureSkinDownload(resID)
                    local entry = import("AvatarSyncData")()
                    entry.SlotID = slotID
                    entry.ItemId = resID
                    entry.ItemID = resID
                    entry.FakeItemID = resID
                    entry.OperationType = ESyncOperation.PutOn
                    applyData:Add(entry)
                    needRep = true
                end
            end

            -- [LOGIC NGỦ ĐÔNG] - TỐI ƯU FPS TUYỆT ĐỐI
            _G.FaceWearStateCache = _G.FaceWearStateCache or {}
            -- Tạo ID định danh riêng biệt cho nhân vật hiện tại tránh trùng lặp
            local cacheKey = tostring(comp) .. "_" .. tostring(slotID)

            if needRep or _G.FaceWearStateCache[cacheKey] ~= resID then
                -- Lần đầu tiên ép hiển thị / Hoặc ID Skin bị thay đổi -> Chạy Full C++
                if slotEnum then
                    if comp.CancelHideAvatarBySlot then comp:CancelHideAvatarBySlot(slotEnum) end
                    if comp.SetAvatarVisibility then comp:SetAvatarVisibility(slotEnum, true, true) end
                end
                if comp.PutOnCustomEquipmentByID then
                    comp:PutOnCustomEquipmentByID(resID)
                end
                
                -- Cập nhật Cache để vòng lặp sau đi vào Ngủ Đông
                _G.FaceWearStateCache[cacheKey] = resID
                ok = true -- Bật cờ để gọi OnRep_BodySlotStateChanged (vẽ lại Mesh)
            else
                -- TRẠNG THÁI NGỦ ĐÔNG: Data đã đúng, Mesh 3D đã được render.
                -- Chỉ chạy hàm cực nhẹ CancelHide để chống Game tự ẩn khi nhặt Mũ bảo hiểm (1,2,3).
                -- BỎ QUA việc Render lại Mesh để tránh Drop FPS.
                if slotEnum and comp.CancelHideAvatarBySlot then 
                    comp:CancelHideAvatarBySlot(slotEnum) 
                end
            end
        end

        -- Gọi lệnh ép cho Mặt nạ (Mask)
        forceApplySlot(maskRes, F.CUST_SLOT.FaceEquipemtSlot, "EAvatarSlotType_FaceEquipemtSlot")
        -- Gọi lệnh ép cho Mắt kính (Glass)
        forceApplySlot(glassRes, F.CUST_SLOT.GlassEquipemtSlot, "EAvatarSlotType_GlassEquipemtSlot")
        
        -- Cập nhật hình ảnh 3D CHỈ KHI THOÁT KHỎI NGỦ ĐÔNG (Khi cần thiết)
        if ok and comp.OnRep_BodySlotStateChanged then
            comp:OnRep_BodySlotStateChanged()
        end
    end)
    return ok
end

function F.getDesiredWear(configKey, cacheResKey, globalKey, syncFn)
    local fixed = MATCH_CONFIG[configKey] and tonumber(MATCH_CONFIG[configKey])
    if fixed and fixed > 0 then return fixed end
    local persistKey = cacheResKey and cacheResKey:gsub("Res$", "")
    if persistKey and PERSIST.configSlots then
        local pr = tonumber(PERSIST.configSlots[persistKey])
        if pr and pr > 0 then return pr end
    end
    if syncFn then syncFn() end
    local v = F.cache()[cacheResKey]
    if v and tonumber(v) > 0 then return tonumber(v) end
    return tonumber(_G[globalKey]) or nil
end

local EQUIP_APPLY = { lastBagWrite = 0, lastHelmetWrite = 0 }

function F.levelSkinID(baseSkin, level)
    level = tonumber(level) or 1
    if level < 1 then level = 1 end
    local mapped = 0
    pcall(function()
        local t = CDataTable.GetTableData("BackpackMapping", baseSkin)
        if t then
            if level <= 1 then mapped = tonumber(t.SkinItemIDLv1) or 0
            elseif level == 2 then mapped = tonumber(t.SkinItemIDLv2) or 0
            else mapped = tonumber(t.SkinItemIDLv3) or 0 end
        end
    end)
    if mapped > 0 then return mapped end
    return baseSkin + (level - 1) * 1000
end

function F.applyEquipSkinToComp(comp, bagRes, helmetRes)
    local applied, found = false, false
    pcall(function()
        local EAvatarSlotType = import("EAvatarSlotType")
        local BackpackUtils = import("BackpackUtils")
        local function doSlot(slotEnum, res, levelFn, lastKey)
            res = tonumber(res) or 0
            if res <= 0 or not slotEnum then return end
            local sync = comp.GetSlotSyncData and comp:GetSlotSyncData(slotEnum)
            if not sync then return end
            local cur = tonumber(sync.ItemID) or 0
            local addID = tonumber(sync.AdditionalItemID) or 0
            if cur <= 0 and addID <= 0 then return end
            found = true
            local lvl = 1
            pcall(function()
                if levelFn then lvl = levelFn(addID > 0 and addID or cur) or 1 end
            end)
            if lvl < 1 then lvl = 1 end
            local target = F.levelSkinID(res, lvl)
            if target > 0 and cur ~= target then
                sync.ItemID = target
                comp:ChangeSlotSyncData(sync)
                applied = true
                EQUIP_APPLY[lastKey] = target
            end
        end
        doSlot(EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot, bagRes,
               BackpackUtils.GetEquipmentBagLevel, "lastBagWrite")
        doSlot(EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot, helmetRes,
               BackpackUtils.GetEquipmentHelmetLevel, "lastHelmetWrite")
    end)
    return applied, found
end

function F.matchApplyEquipmentSkin(char, bagRes, helmetRes)
    bagRes = tonumber(bagRes) or 0
    helmetRes = tonumber(helmetRes) or 0
    if bagRes <= 0 and helmetRes <= 0 then return true end
    local comp = char.CharacterAvatarComp2_BP
    if not slua.isValid(comp) then return false end

    local applied, found = F.applyEquipSkinToComp(comp, bagRes, helmetRes)

    if applied then
        pcall(function()
            if comp.OnRep_BodySlotStateChanged then comp:OnRep_BodySlotStateChanged() end
        end)
        return true
    end
    return found
end

function F.hookEquipmentRectify()
    _G.AddOutfitEquipRectifyFn = function(self)
        pcall(function()
            if self.IsLobbyActor and self:IsLobbyActor() then return end
            if not (self.IsSelf and self:IsSelf()) then return end
            local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
            local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
            if (tonumber(bagRes) or 0) <= 0 and (tonumber(helmetRes) or 0) <= 0 then return end
            F.applyEquipSkinToComp(self, bagRes, helmetRes)
        end)
    end
    pcall(function()
        local MCAC = require("GameLua.Mod.TPlan.Component.MetroCharacterAvatarComponent")
        if MCAC._AddOutfitRectifyHooked then return end
        MCAC._AddOutfitRectifyHooked = true
        local o = MCAC.ProcessClientAvatarRectify
        MCAC.ProcessClientAvatarRectify = function(self)
            o(self)
            if _G.AddOutfitEquipRectifyFn then _G.AddOutfitEquipRectifyFn(self) end
        end
    end)
end

function F.applyAirborneSlots(char, forceInAir)
    local comp = F.getAvatarComp2(char)
    if not comp or not slua.isValid(comp) then return false end
    pcall(function() F.syncAirborneToDataMgr() end)
    local inAir = forceInAir == true or F.isCharacterAirborne(char)
    local any = false
    local paraRes = F.getDesiredParachuteRes()
    if paraRes and paraRes > 0 then
        any = true
        if not F.isResourcesReady(paraRes) then F.requestResourceDownload(paraRes) end
        F.setMakeSkin(comp, paraRes, F.CUST_SLOT.ParachuteEquipemtSlot, { inAir = inAir })
    end
    local gliderRes = F.getDesiredGliderRes()
    if gliderRes and gliderRes > 0 then
        any = true
        if not F.isResourcesReady(gliderRes) then F.requestResourceDownload(gliderRes) end
        F.setMakeSkin(comp, gliderRes, F.CUST_SLOT.GlideEquipemtSlot, { inAir = inAir })
    end
    return any
end

function F.matchApplyBodyWear(char)
    local pieces = {}
    if not F.getDesiredOutfit() then
        pieces[#pieces + 1] = {
            F.getDesiredWear("tshirtRes", "tshirtRes", "AddOutfitLastLobbyTshirtRes", F.syncBodyCacheFromLobby),
            F.CUST_SLOT.ClothesEquipemtSlot, "Футболка",
        }
    end
    pieces[#pieces + 1] = { F.getDesiredWear("pantsRes", "pantsRes", "AddOutfitLastLobbyPantsRes", F.syncBodyCacheFromLobby), F.CUST_SLOT.PantsEquipemtSlot, "Брюки" }
    pieces[#pieces + 1] = { F.getDesiredWear("shoesRes", "shoesRes", "AddOutfitLastLobbyShoesRes", F.syncBodyCacheFromLobby), F.CUST_SLOT.ShoesEquipemtSlot, "Обувь" }
    pieces[#pieces + 1] = { F.getDesiredWear("glovesRes", "glovesRes", "AddOutfitLastLobbyGlovesRes", F.syncBodyCacheFromLobby), F.CUST_SLOT.HandEffectEquipemtSlot, "Перчатки" }
    local any, okAll = false, true
    for _, p in ipairs(pieces) do
        local res, slot, label = p[1], p[2], p[3]
        if res and res > 0 then
            any = true
            okAll = F.matchApplyWearItem(char, res, slot, label) and okAll
        end
    end
    local anyAir = F.applyAirborneSlots(char, false)
    if anyAir then any = true end
    local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
    local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
    if (tonumber(bagRes) or 0) > 0 or (tonumber(helmetRes) or 0) > 0 then
        any = true
        okAll = F.matchApplyEquipmentSkin(char, bagRes, helmetRes) and okAll
    end
    return not any or okAll
end

function F.matchApplyAllSlots(char)
    if not char then return false end
    F.syncGlobalWearSkins()
    local comp = F.getAvatarComp2(char)
    if not comp then return false end

    local entries = {}
    local function add(skin, slot)
        skin = tonumber(skin)
        if skin and skin > 0 and slot then entries[#entries + 1] = { skin, slot } end
    end
    add(_G.HatSkin, F.CUST_SLOT.HatEquipemtSlot)
    add(_G.SuitSkin, F.CUST_SLOT.ClothesEquipemtSlot)
    add(_G.PantsSkin, F.CUST_SLOT.PantsEquipemtSlot)
    add(_G.ShoesSkin, F.CUST_SLOT.ShoesEquipemtSlot)
    add(_G.GlovesSkin, F.CUST_SLOT.HandEffectEquipemtSlot)
    add(_G.MaskSkin, F.CUST_SLOT.FaceEquipemtSlot)
    add(_G.GlassSkin, F.CUST_SLOT.GlassEquipemtSlot)

    local ok = false
    if #entries > 0 then
        ok = F.applySlotSkinBatch(comp, entries, { forceRep = true })
        if not ok then
            for _, e in ipairs(entries) do
                if F.setMakeSkin(comp, e[1], e[2], { allowPutOn = true }) then ok = true end
            end
        end
    end

    F.applyAirborneSlots(char, false)

    local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
    local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
    if (tonumber(bagRes) or 0) > 0 or (tonumber(helmetRes) or 0) > 0 then
        ok = F.matchApplyEquipmentSkin(char, bagRes, helmetRes) or ok
    end

    return ok or #entries == 0
end

function F.matchApplyHat(char)
    local hatRes = tonumber(F.getDesiredHat())
    if not hatRes or hatRes <= 0 then return true end
    char = char or F.getLocalChar()
    if not char then return false end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end
    local slotID = F.CUST_SLOT.HatEquipemtSlot
    local ok = false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local found = false
        for i = 0, applyData:Num() - 1 do
            local equipment = applyData:Get(i)
            if equipment and equipment.SlotID == slotID then
                found = true
                local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                if cur ~= hatRes then
                    F.ensureSkinDownload(hatRes)
                    equipment.ItemId = hatRes
                    if equipment.ItemID ~= nil then equipment.ItemID = hatRes end
                    if equipment.FakeItemID ~= nil then equipment.FakeItemID = hatRes end
                    applyData:Set(i, equipment)
                end
                ok = true
                break
            end
        end
        if not found then
            F.ensureSkinDownload(hatRes)
            local ESyncOperation = import("ESyncOperation")
            local entry = import("AvatarSyncData")()
            entry.SlotID = slotID
            entry.ItemId = hatRes
            entry.ItemID = hatRes
            entry.FakeItemID = hatRes
            entry.OperationType = ESyncOperation.PutOn
            applyData:Add(entry)
            ok = true
        end
        
    end)
    return ok
end

local _avatarItemsRegistered = false

function F.getDesiredWeaponSkins()
    if PERF.desiredSkins then return PERF.desiredSkins end
    F.syncWeaponCacheFromLobby()
    local out, seen = {}, {}
    local function add(res)
        res = tonumber(res)
        if res and res > 0 and not seen[res] then seen[res] = true; out[#out+1] = res end
    end
    for wid, w in pairs(F.cache().weapons) do
        if wid ~= MELEE_ID and w.resID then add(w.resID) end
    end
    if MATCH_CONFIG.weaponSkins then
        for _, res in pairs(MATCH_CONFIG.weaponSkins) do add(res) end
    end
    PERF.desiredSkins = out
    return out
end

function F._cacheSkinTarget(weaponResID, skin)
    if skin and skin > 0 then PERF.skinTarget[weaponResID] = skin else PERF.skinTarget[weaponResID] = 0 end
    return skin
end

local GUN_MASTER_SYN_SLOT = 7

function F.findSkinSlotInSynData(weapon)
    if not slua.isValid(weapon) then return GUN_MASTER_SYN_SLOT, 0 end
    local arr = weapon.synData
    if not arr or not slua.isValid(arr) then return GUN_MASTER_SYN_SLOT, 0 end
    local count = 0
    pcall(function() count = arr:Num() end)
    for i = 0, math.min(count - 1, 15) do
        local ok2, att = pcall(function() return arr:Get(i) end)
        if ok2 and att then
            local ok3, defRef = pcall(slua.IndexReference, att, "defineID")
            if ok3 and defRef then
                local tid = 0
                pcall(function() tid = tonumber(defRef.TypeSpecificID) or 0 end)
                if tid >= 1000000 then
                    return i, tid
                end
            end
        end
    end
    return GUN_MASTER_SYN_SLOT, 0
end

function F.resolveWeaponTypeID(weaponResID)
    weaponResID = tonumber(weaponResID) or 0
    if weaponResID <= 0 then return 0 end
    local found = 0
    pcall(function()
        local wc = CDataTable.GetTableData("WeaponConfig", weaponResID)
        if wc then found = tonumber(wc.WeaponID or wc.WeaponId or wc.weaponID or 0) end
    end)
    if found > 0 then return found end
    pcall(function()
        local ic = CDataTable.GetTableData("Item", weaponResID)
        if ic then found = tonumber(ic.WeaponID or ic.weaponId or 0) end
    end)
    return found > 0 and found or weaponResID
end

function F.findTargetSkinForWeaponRes(weaponResID)
    weaponResID = tonumber(weaponResID) or 0
    if weaponResID <= 0 then return nil end
    local cached = PERF.skinTarget[weaponResID]
    if cached ~= nil then return cached == 0 and nil or cached end

    local memSkin = F.getMatchWeaponSkin(weaponResID)
    if memSkin then return F._cacheSkinTarget(weaponResID, memSkin) end
    local typeID = F.resolveWeaponTypeID(weaponResID)
    if typeID > 0 and typeID ~= weaponResID then
        memSkin = F.getMatchWeaponSkin(typeID)
        if memSkin then return F._cacheSkinTarget(weaponResID, memSkin) end
    end

    if MATCH_CONFIG.weaponSkins and MATCH_CONFIG.weaponSkins[weaponResID] then
        local fixed = tonumber(MATCH_CONFIG.weaponSkins[weaponResID])
        if fixed and fixed > 0 then return F._cacheSkinTarget(weaponResID, fixed) end
    end

    for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
        local wid = F.weaponIdFromSkin(skinRes)
        if wid and tonumber(wid) == weaponResID then return F._cacheSkinTarget(weaponResID, skinRes) end
    end

    local typeID = F.resolveWeaponTypeID(weaponResID)
    if typeID > 0 and typeID ~= weaponResID then
        if MATCH_CONFIG.weaponSkins and MATCH_CONFIG.weaponSkins[typeID] then
            local fixed = tonumber(MATCH_CONFIG.weaponSkins[typeID])
            if fixed and fixed > 0 then return F._cacheSkinTarget(weaponResID, fixed) end
        end
        for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
            local wid = F.weaponIdFromSkin(skinRes)
            if wid and tonumber(wid) == typeID then return F._cacheSkinTarget(weaponResID, skinRes) end
        end
    end

    local avatarMatch = nil
    pcall(function()
        local AU = import("AvatarUtils")
        local weaponBase = AU.GetWeaponAvatarParentID(AU.GetBPIDByResID(weaponResID), false)
        if not weaponBase or weaponBase <= 0 then return end
        for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
            local skinBase = AU.GetWeaponAvatarParentID(AU.GetBPIDByResID(skinRes), false)
            if skinBase and skinBase > 0 and skinBase == weaponBase then
                avatarMatch = skinRes
                return
            end
        end
    end)
    if avatarMatch then return F._cacheSkinTarget(weaponResID, avatarMatch) end

    local c = F.cfg(weaponResID)
    local st = F.subType(c)
    if st and GUN_SUB[st] and MATCH_CONFIG.weaponSkins then
        for _, skinRes in pairs(MATCH_CONFIG.weaponSkins) do
            local skinWid = F.weaponIdFromSkin(skinRes)
            if skinWid then
                local sc = F.cfg(tonumber(skinWid))
                if sc and F.subType(sc) == st then return F._cacheSkinTarget(weaponResID, skinRes) end
            end
            local sc = F.cfg(skinRes)
            if sc and GUN_SUB[F.subType(sc)] and F.subType(sc) == st then return F._cacheSkinTarget(weaponResID, skinRes) end
        end
    end

    PERF.skinTarget[weaponResID] = 0
    return nil
end

function F.getSynMasterSkinID(weapon)
    if not slua.isValid(weapon) then return 0 end
    local id = 0
    pcall(function()
        local slot, tid = F.findSkinSlotInSynData(weapon)
        id = tid
        if id == 0 then
            local arr = weapon.synData
            if not arr or not slua.isValid(arr) then return end
            local att = arr:Get(GUN_MASTER_SYN_SLOT)
            if not att then return end
            id = slua.IndexReference(att, "defineID").TypeSpecificID or 0
        end
    end)
    return id
end

_G.AddOutfitSkinIdMappings = _G.AddOutfitSkinIdMappings or {}
_G.AddOutfitLastAppliedSkin = _G.AddOutfitLastAppliedSkin or {}

function F.buildSkinMappings()
    if not PERF.mappingsDirty then return end
    F.syncWeaponCacheFromLobby()
    PERF.mappingsDirty = false
    local m = _G.AddOutfitSkinIdMappings
    for k in pairs(m) do m[k] = nil end
    for wid, w in pairs(F.cache().weapons) do
        wid = tonumber(wid)
        if wid and w.resID and w.resID > 0 then
            m[wid] = { tonumber(w.resID) }
        end
    end
    if MATCH_CONFIG.weaponSkins then
        for weaponKey, skinRes in pairs(MATCH_CONFIG.weaponSkins) do
            weaponKey = tonumber(weaponKey)
            skinRes = tonumber(skinRes)
            if weaponKey and skinRes and skinRes > 0 and not m[weaponKey] then
                m[weaponKey] = { skinRes }
            end
        end
    end
end

function F.get_skin_id(currentGunId, maxIt)
    currentGunId = tonumber(currentGunId) or 0
    maxIt = tonumber(maxIt) or 0
    if currentGunId <= 0 and maxIt <= 0 then return 0 end
    F.buildSkinMappings()
    if maxIt > 0 then
        local fromMem = F.getMatchWeaponSkin(maxIt)
        if fromMem then return fromMem end
    end
    local fromMem2 = F.getMatchWeaponSkin(F.resolveWeaponTypeID(currentGunId))
    if fromMem2 then return fromMem2 end
    local m = _G.AddOutfitSkinIdMappings
    if maxIt > 0 and m[maxIt] and m[maxIt][1] then return tonumber(m[maxIt][1]) end
    local list = m[currentGunId]
    if list and list[1] then return tonumber(list[1]) end
    local typeId = F.resolveWeaponTypeID(currentGunId)
    if typeId > 0 and m[typeId] and m[typeId][1] then return tonumber(m[typeId][1]) end
    local target = F.findTargetSkinForWeaponRes(maxIt > 0 and maxIt or currentGunId)
    if target then return target end
    return currentGunId
end

function F.applySkinToWeaponRef(CurWeapon)
    if not slua.isValid(CurWeapon) then return false end
    local AttachmentArray = CurWeapon.synData
    if not AttachmentArray or not slua.isValid(AttachmentArray) then return false end

    local AttachmentData = AttachmentArray:Get(GUN_MASTER_SYN_SLOT)
    if not AttachmentData then return false end

    local current_gunid = 0
    pcall(function() current_gunid = slua.IndexReference(AttachmentData, "defineID").TypeSpecificID or 0 end)
    if not current_gunid or current_gunid <= 0 then return false end

    local MaxIt = 0
    pcall(function()
        if CurWeapon.GetWeaponID then MaxIt = CurWeapon:GetWeaponID() end
        if MaxIt <= 0 then MaxIt = CurWeapon:GetItemDefineID().TypeSpecificID end
    end)
    MaxIt = tonumber(MaxIt) or 0
    local tmp_id = F.get_skin_id(current_gunid, MaxIt)
    tmp_id = tonumber(tmp_id) or 0
    if tmp_id <= 0 or MaxIt <= 0 then return false end
    
    local changedAny = false

    -- LOGIC 1: LẤY ID HÌNH ẢNH ĐANG HIỂN THỊ THỰC TẾ
    local wac = CurWeapon.WeaponAvatarComponent
    local currentVisualID = 0
    if slua.isValid(wac) then currentVisualID = wac.CachedLoadedID or 0 end

    -- NẾU SÚNG CHÍNH CHƯA PHẢI LÀ SKIN VIP -> THAY ĐỔI DATA
    if currentVisualID ~= tmp_id then
        changedAny = true
        pcall(function()
            local defRef = slua.IndexReference(AttachmentData, "defineID")
            defRef.TypeSpecificID = tmp_id
            local c0 = F.cfg(tmp_id)
            if c0 and c0.ItemType and defRef.Type ~= nil then defRef.Type = c0.ItemType end
            AttachmentData.operationType = 0
            AttachmentArray:Set(GUN_MASTER_SYN_SLOT, AttachmentData)
        end)
    end

    -- LOGIC 2: XỬ LÝ PHỤ KIỆN (ATTACHMENTS)
    if _G.LexusConfig.SkinAttachment and tmp_id >= 1000000 and _G.VIP_Attachments and _G.VIP_Attachments[tmp_id] then
        local attachSkinConfig = _G.VIP_Attachments[tmp_id]
        local baseAttachMap = _G.BaseAttachToIndex
        
        if attachSkinConfig and baseAttachMap then
            for AttachIdx = 0, 5 do 
                pcall(function()
                    local attachData = AttachmentArray:Get(AttachIdx)
                    if attachData then
                        local defineIDRef = slua.IndexReference(attachData, "defineID")
                        if defineIDRef then
                            local attachmentId = defineIDRef.TypeSpecificID
                            if attachmentId and attachmentId > 0 then
                                local baseAttId = attachmentId
                                if baseAttId > 1000000 then
                                    local strId = tostring(baseAttId)
                                    if #strId >= 9 then baseAttId = tonumber(string.sub(strId, 2, 7)) or baseAttId end
                                end

                                local mapIndex = baseAttachMap[baseAttId]
                                if mapIndex then
                                    local targetAttachId = attachSkinConfig[mapIndex]
                                    if targetAttachId and targetAttachId > 0 and targetAttachId ~= attachmentId then
                                        defineIDRef.TypeSpecificID = targetAttachId
                                        attachData.defineID = defineIDRef
                                        AttachmentArray:Set(AttachIdx, attachData)
                                        changedAny = true
                                        
                                        -- Xóa cache Phụ kiện cũ để game Load phụ kiện VIP
                                        if slua.isValid(wac) then
                                            if wac.ClearMeshPathCacheBySlot then wac:ClearMeshPathCacheBySlot(AttachIdx) end
                                            if wac.ClearMeshBySlot then wac:ClearMeshBySlot(AttachIdx, true, true) end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end)
            end
        end
    end

    -- LOGIC 3: LỆNH THẦN THÁNH ÉP GAME VẼ LẠI MESH NGAY TRÊN TAY
    if changedAny then
        pcall(function()
            if slua.isValid(wac) then
                -- Nếu là súng mới nhặt, xóa cái vỏ súng cũ kĩ đi
                if currentVisualID ~= tmp_id then
                    if wac.ClearMeshPathCacheBySlot then wac:ClearMeshPathCacheBySlot(0) end
                    if wac.ClearMeshBySlot then wac:ClearMeshBySlot(0, true, true) end
                end
                
                if CurWeapon.DelayHandleAvatarMeshChanged then
                    CurWeapon:DelayHandleAvatarMeshChanged()
                end
                if wac.ReloadAllEquippedAvatar then
                    wac:ReloadAllEquippedAvatar(1) 
                end
            end
        end)
        _G.AddOutfitLastAppliedSkin[MaxIt] = tmp_id
        return true
    end
    
    return false
end

function _G.equip_weapon_avatar(uCharacter)
    if not uCharacter or not slua.isValid(uCharacter) then return false end
    F.buildSkinMappings()
    local WeaponManager = uCharacter:GetWeaponManager()
    if not WeaponManager or not slua.isValid(WeaponManager) then return false end
    local uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
    if not uWeaponList or not slua.isValid(uWeaponList) then return false end

    local appliedAny = false
    for i = 0, uWeaponList:Num() - 1 do
        local CurWeapon = uWeaponList:Get(i)
        if slua.isValid(CurWeapon) and F.applySkinToWeaponRef(CurWeapon) then
            appliedAny = true
        end
    end
    return appliedAny
end

function F.equipWeaponAvatarSynData(char)
    return _G.equip_weapon_avatar(char)
end

F.applySkinToWeapon = F.applySkinToWeaponRef

function F.registerWeaponAvatarItems(char)
    local pc = char.GetPlayerControllerSafety and char:GetPlayerControllerSafety()
    if not slua.isValid(pc) then return false end
    local AU = import("AvatarUtils")
    local BU = import("BackpackUtils")
    local addedCount = 0

    for _, resID in ipairs(F.getDesiredWeaponSkins()) do
        local doneDirect = false
        pcall(function()
            if pc.AddWeaponAvatarItem then
                pc:AddWeaponAvatarItem(tonumber(resID))
                doneDirect = true
                addedCount = addedCount + 1
            end
        end)
        if not doneDirect then
            pcall(function()
                local skinBPID = BU.GetBPIDByResID(tonumber(resID))
                local arr = slua.Array(UEnums.EPropertyClass.Int)
                local parents = AU.GetWeaponAvatarParentIDList(skinBPID, arr, false)
                if parents and parents.Num and parents:Num() > 0 and pc.WeaponAvatarItemList then
                    for _, parentID in pairs(parents) do
                        pc.WeaponAvatarItemList:Add(parentID, skinBPID)
                    end
                    addedCount = addedCount + 1
                end
            end)
        end
    end

    if addedCount == 0 then return false end

    pcall(function() if pc.InitWeaponAvatarItems then pc:InitWeaponAvatarItems() end end)
    pcall(function() if pc.OnWeaponAvatarUpdate then pc:OnWeaponAvatarUpdate() end end)
    return true
end

function F.reloadCurrentWeaponAvatar(char)
    pcall(function()
        local weapon = char.GetCurrentWeapon and char:GetCurrentWeapon()
        if not slua.isValid(weapon) then return end
        local wac = weapon.WeaponAvatarComponent
        if slua.isValid(wac) then
            local ES = import("EWeaponAttachmentSocketType")
            pcall(function() wac:ClearMeshPathCacheBySlot(ES.MasterGun) end)
            pcall(function() wac:ClearMeshBySlot(ES.MasterGun, true, true) end)
        end
        if weapon.DelayHandleAvatarMeshChanged then
            weapon:DelayHandleAvatarMeshChanged()
        elseif slua.isValid(wac) and wac.ReloadAllEquippedAvatar then
            local ESlotDescDiff = import("ESlotDescDiff")
            wac:ReloadAllEquippedAvatar(ESlotDescDiff.MeshDiff)
        end
    end)
end

local _weaponDiagDone = false
local _weaponApplied = false
local _lastWeaponResID = 0
local _weaponSpawnHooked = false

function F.onWeaponLuaInit(_, _, weapon)
    if _G.LicenseValid ~= true then return end
    if not weapon or not slua.isValid(weapon) then return end
    local char = F.getLocalChar()
    if not char then return end
    local owner = nil
    pcall(function()
        if weapon.GetOwnerPawn then owner = weapon:GetOwnerPawn() end
    end)
    if not slua.isValid(owner) or owner ~= char then return end
    pcall(function()
        char:AddGameTimer(0.15, false, function()
            local c = F.getLocalChar()
            if c and slua.isValid(weapon) then
                F.applySkinToWeapon(weapon)
                _weaponApplied = false
            end
        end)
    end)
end

function F.hookWeaponSpawn()
    if _weaponSpawnHooked then return end
    pcall(function()
        if EventSystem and EventSystem.registEvent and EVENTTYPE_PLAYEREVENT_WEAPON and EVENTID_PLAYEREVENT_WEAPON_LUA_INIT then
            EventSystem:registEvent(EVENTTYPE_PLAYEREVENT_WEAPON, EVENTID_PLAYEREVENT_WEAPON_LUA_INIT, onWeaponLuaInit)
            _weaponSpawnHooked = true
        end
    end)
end

function F.matchApplyWeaponSkin(char)
    if _G.LicenseValid ~= true then return false end
    if not _avatarItemsRegistered then
        _avatarItemsRegistered = F.registerWeaponAvatarItems(char)
    end

    local curWeapon = char.GetCurrentWeapon and char:GetCurrentWeapon()
    if not slua.isValid(curWeapon) then return false end

    local currentVisualID = 0
    pcall(function()
        local wac = curWeapon.WeaponAvatarComponent
        if slua.isValid(wac) then currentVisualID = wac.CachedLoadedID or 0 end
    end)

    local curWeaponResID = 0
    pcall(function() curWeaponResID = curWeapon:GetItemDefineID().TypeSpecificID end)
    local targetSkin = F.findTargetSkinForWeaponRes(curWeaponResID) or curWeaponResID

    local isVisualMatched = false
    if currentVisualID > 0 and currentVisualID == targetSkin then
        isVisualMatched = true
    end

    -- [HỆ THỐNG SMART WATCHER V3] Quét toàn bộ Súng trên tay & Súng trong Balo
    if not _G.SmartWeaponWatcherActive then
        _G.SmartWeaponWatcherActive = true
        pcall(function()
            local ticker = require("common.time_ticker")
            if ticker and ticker.AddTimerLoop then
                ticker.AddTimerLoop(0, function()
                    if not _G.LexusConfig.ModSkin then return end
                    
                    -- [CỜ NGỦ ĐÔNG IN-GAME]: Nếu đã ra Sảnh -> Ngủ luôn, không chạy gì hết!
                    if _G.AddOutfit and not _G.AddOutfit.isInRealMatch() then return end
                    
                    local pController = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
                    if not pController or not slua.isValid(pController) then return end
                    local pChar = pController:GetPlayerCharacterSafety()
                    if not pChar or not slua.isValid(pChar) then return end
                    
                    -- Thay vì chỉ lấy súng trên tay, lấy luôn KHO VŨ KHÍ (Weapon Manager)
                    local WeaponManager = pChar:GetWeaponManager()
                    if not WeaponManager or not slua.isValid(WeaponManager) then return end
                    local uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
                    if not uWeaponList or not slua.isValid(uWeaponList) then return end
                    
                    local count = uWeaponList:Num()
                    -- Lặp qua từng khẩu súng bạn đang sở hữu (Súng 1, Súng 2, Lục, Dao)
                    for i = 0, count - 1 do
                        local wep = uWeaponList:Get(i)
                        if slua.isValid(wep) then
                            -- Kiểm tra data (synData) của súng xem đã là Data VIP chưa
                            local synSkinID = F.getSynMasterSkinID(wep)
                            local baseID = 0
                            pcall(function() baseID = wep:GetItemDefineID().TypeSpecificID end)
                            local tSkin = F.findTargetSkinForWeaponRes(baseID) or baseID
                            
                            -- NẾU DATA CHƯA PHẢI LÀ VIP -> Vừa lụm thẳng vào Balo -> Bắn lệnh Load ngầm!
                            -- HOẶC bật Skin Phụ Kiện -> Kiểm tra phụ kiện
                            if synSkinID ~= tSkin or _G.LexusConfig.SkinAttachment then
                                if _G.AddOutfit and _G.AddOutfit.applySkinToWeapon then
                                    _G.AddOutfit.applySkinToWeapon(wep)
                                end
                            end
                        end
                    end
                end, -1, 0.4) 
            end
        end)
    end

    -- BÁO CÁO HOÀN THÀNH: Nếu súng cầm trên tay đã xong xuôi thì khóa luồng gốc của Engine
    if isVisualMatched and not _G.LexusConfig.SkinAttachment then
        _weaponApplied = true
        return true
    end

    F.buildSkinMappings()
    local okSyn = F.applySkinToWeapon(curWeapon)

    return okSyn
end

local _matchTimer = nil
local _matchWearDone = false

function F.startMatchWatcher(char)
    if _matchTimer or PERF.matchActive then return end
    PERF.matchActive = true
    local skipWear = PERF.wearDoneThisMatch
    _matchWearDone = skipWear
    _avatarItemsRegistered = false
    _weaponDiagDone = false
    _weaponApplied = false
    _lastWeaponResID = 0
    local elapsed = 0

    _matchTimer = char:AddGameTimer(MATCH_TICK_SEC, true, function()
        elapsed = elapsed + MATCH_TICK_SEC
        local cur = F.getLocalChar()
        if not cur or not slua.isValid(cur) then return end

        if not _matchWearDone then
            _matchWearDone = F.matchApplyAllSlots(cur)
        end
        F.matchApplyHat(cur)
        F.matchApplyFaceWear(cur) -- [FIX VIP] Bổ sung lệnh gọi ép Kính & Mặt Nạ chạy liên tục giống Mũ
        if not _weaponApplied then
            F.matchApplyWeaponSkin(cur)
        end
        if F.isCharacterAirborne(cur) then
            F.applyAirborneSlots(cur, true)
        end

        if (_matchWearDone and _weaponApplied) or elapsed >= MATCH_MAX_SEC then
            if _matchWearDone then
                PERF.wearDoneThisMatch = true
            end
            if _matchTimer and cur.RemoveGameTimer then
                pcall(function() cur:RemoveGameTimer(_matchTimer) end)
            end
            _matchTimer = nil
            PERF.matchActive = false
        end
    end)
end

function F.stopMatchWatcher()
    if _matchTimer then
        pcall(function()
            local char = F.getLocalChar()
            if char and char.RemoveGameTimer then char:RemoveGameTimer(_matchTimer) end
        end)
        _matchTimer = nil
    end
    PERF.matchActive = false
    PERF.wearDoneThisMatch = false
    _matchWearDone = false
    _avatarItemsRegistered = false
    _weaponApplied = false
    _weaponDiagDone = false
    _lastWeaponResID = 0
end

function F.hookAirborneCache()
    if _G.AddOutfitAirborneHooked then return end
    _G.AddOutfitAirborneHooked = true
    pcall(function()
        if not EventSystem or not EventSystem.registEvent then return end
        if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_ITEM_LIST then
            EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST, function()
                F.syncAirborneCacheFromLobby()
            end)
        end
    end)
end

function F.hookPutOnRsp()
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        local o = wl.on_puton_rsp
        wl.on_puton_rsp = function(self, res, item, olditem, index, extra)
            o(self, res, item, olditem, index, extra)
            if not item or not item.instid then return end
            local resID = tonumber(item.res_id)
            local insID = tonumber(item.instid)
            if not resID or not insID then return end
            local c = F.cfg(resID)
            local st = F.subType(c)
            if st == OUTFIT_SUB then
                F.saveEquip(resID, insID)
            elseif st == HAT_SUB or FACE_SUBS[st] or BODY_SUBS[st] or HELMET_SUBS[st]
                or st == PARACHUTE_SUB or F.isGlideRes(resID) or st == GLOVES_SUB then
                F.saveEquip(resID, insID)
            elseif F.isParachuteRes(resID) or F.isGlideRes(resID) then
                F.saveEquip(resID, insID)
            elseif HEAD_SUBS[st] then
                F.saveEquip(resID, insID)
            elseif GUN_SUB[st] then
                local wid = F.weaponIdFromSkin(resID)
                if wid then F.cacheWeaponSkinFromIns(wid, insID) end
            elseif st == MELEE_ID then
                F.cacheWeaponSkinFromIns(MELEE_ID, insID)
            elseif F.isInjectedIns(insID) then
                F.saveEquip(resID, insID)
            end
        end
    end)
end

function F.hookLobbyWeaponCache()
    if _G.AddOutfitLobbyWeaponCacheHooked then return end
    _G.AddOutfitLobbyWeaponCacheHooked = true
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        local oRsp = Arm.install_weapon_skin_rsp
        Arm.install_weapon_skin_rsp = function(client_data, errorCode, weapon_id, instanceID)
            oRsp(client_data, errorCode, weapon_id, instanceID)
            if (errorCode == 0 or errorCode == NET_OK) and F.isWeaponSkinIns(instanceID) then
                F.cacheWeaponSkinFromIns(weapon_id, instanceID)
            end
        end
        local oH = Arm.HandleWeaponSkinChange
        Arm.HandleWeaponSkinChange = function(client_data, weapon_id, instanceID)
            oH(client_data, weapon_id, instanceID)
            if F.isWeaponSkinIns(instanceID) then
                F.cacheWeaponSkinFromIns(weapon_id, instanceID)
            end
        end
    end)
    pcall(function()
        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
        local o = wgl.on_put_on_weapon_wear_rsp
        wgl.on_put_on_weapon_wear_rsp = function(self, client_data, res, weapon_id, new_skin_id, extra_weapon_list)
            o(self, client_data, res, weapon_id, new_skin_id, extra_weapon_list)
            if res == 0 or res == NET_OK then
                F.cacheWeaponSkinFromIns(weapon_id, new_skin_id)
            end
        end
    end)
    pcall(function()
        if not EventSystem or not EventSystem.registEvent then return end
        if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
            EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, function(_, _, resOrFlag, weapon_id)
                weapon_id = tonumber(weapon_id)
                if weapon_id and weapon_id > 0 then
                    pcall(function()
                        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
                        local insID = tonumber(wgl:GetSkinIdByWeaponID(weapon_id)) or 0
                        if insID > 0 then F.cacheWeaponSkinFromIns(weapon_id, insID) end
                    end)
                elseif tonumber(resOrFlag) and tonumber(resOrFlag) > 100000 then
                    pcall(function()
                        local wid = F.weaponIdFromSkin(resOrFlag)
                        if wid then
                            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                            local ins = wd.GetWardrobeInsIdByResId and wd:GetWardrobeInsIdByResId(resOrFlag)
                            if ins and ins > 0 then F.cacheWeaponSkinFromIns(wid, ins) end
                        end
                    end)
                end
            end)
        end
    end)
    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        local oHeadReq = WRH.send_depot_set_head_show_req
        WRH.send_depot_set_head_show_req = function(insID)
            insID = tonumber(insID) or 0
            if insID > 0 and F.isInjectedIns(insID) then
                local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                local d = wd:GetHallDepotItemDataByInsID(insID)
                if d and d.resID then
                    F.saveEquip(tonumber(d.resID), insID)
                end
                local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
                fbd:SetHeadShow(insID)
                WRH.on_depot_set_head_show_rsp(NET_OK, insID)
                return
            end
            return oHeadReq(insID)
        end
        local oHead = WRH.on_depot_set_head_show_rsp
        WRH.on_depot_set_head_show_rsp = function(err_code, id)
            oHead(err_code, id)
            if err_code ~= 0 and err_code ~= NET_OK then return end
            id = tonumber(id) or 0
            if id <= 0 then return end
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(id)
            if d and d.resID then
                local st = tonumber(d.itemSubType or F.subType(F.cfg(d.resID)))
                if st == HAT_SUB or HELMET_SUBS[st] then
                    F.saveEquip(tonumber(d.resID), id)
                end
            end
        end
    end)
end

function F.hookWardrobePutOnReq()
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        if wl._AddOutfitPutOnReqHooked then return end
        wl._AddOutfitPutOnReqHooked = true
        local oReq = wl.wardrobe_puton_req
        wl.wardrobe_puton_req = function(self, insID, extra)
            insID = tonumber(insID)
            F.ensureDepotItemValid(insID)
            if F.tryLocalWearByIns(insID) then return end
            return oReq(self, insID, extra)
        end
        if not wl._AddOutfitPutOnDataHooked then
            wl._AddOutfitPutOnDataHooked = true
            local oData = wl.wardrobe_puton_data_req
            wl.wardrobe_puton_data_req = function(self, itemData)
                if itemData then
                    local insID = tonumber(itemData.ins_id or itemData.insID)
                    local resID = tonumber(itemData.res_id or itemData.resID)
                    F.clearItemExpire(itemData, insID, resID)
                    F.ensureDepotItemValid(insID, resID)
                    if insID and F.tryLocalWearByIns(insID) then return end
                end
                return oData(self, itemData)
            end
        end
    end)
end

local _bootstrapNotified = false

function F.bootstrapMatch(char)
    if _G.LicenseValid ~= true then return false end
    char = char or F.getLocalChar()
    if not char or not slua.isValid(char) then return false end
    if PERF.matchActive then return true end
    local now = os.clock()
    if (now - PERF.lastBootstrapAt) < BOOTSTRAP_COOLDOWN then return false end
    PERF.lastBootstrapAt = now
    F.syncWeaponCacheFromLobby(true)
    F.applyPersistSlotsToCache()
    F.cleanArmoryPollution()
    F.syncGlobalWearSkins()
    F.syncAirborneToDataMgr()
    pcall(function() F.applyAirborneSlots(char, F.isCharacterAirborne(char)) end)
    if _G.LexusConfig and _G.LexusConfig.ModSkin == true then
        F.syncVehicleCacheFromDataMgr()
        F.syncVehicleSlotsToDataMgr()
        pcall(function() F.applyVehicleSkinsToPC(F.getPC()) end)
        F.startVehicleSkinTicker()
    end
    pcall(function()
        local v = F.getMatchVehicle()
        if slua.isValid(v) then F.autoApplyVehicleSkinOnEnter(v) end
    end)
    _weaponApplied = false
    _weaponDiagDone = false
    _matchApplied = false
    if not _bootstrapNotified then
        _bootstrapNotified = true
    end
    F.startMatchWatcher(char)
    return true
end

function F.hookMatchAvatar()
    pcall(function()
        local CAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent")
        local o = CAC.OnAvatarAllMeshLoadedLua
        CAC.OnAvatarAllMeshLoadedLua = function(self)
            o(self)
            pcall(function()
                if self.IsLobbyActor and self:IsLobbyActor() then return end
                local isSelf = self.IsSelf and self:IsSelf()
                if not isSelf then return end
                if PERF.wearDoneThisMatch or PERF.matchActive then return end
                local char = F.getLocalChar()
                if char and char.AddGameTimer then
                    char:AddGameTimer(0.5, false, function() F.bootstrapMatch(char) end)
                end
            end)
        end
    end)
    pcall(function()
        local WAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.WeaponAvatarComponent")
        local oLoad = WAC.OnWeaponAvatarLoadedLua
        WAC.OnWeaponAvatarLoadedLua = function(self, slotID, definedID)
            oLoad(self, slotID, definedID)
            pcall(function()
                if self.IsLobbyActor and self:IsLobbyActor() then return end
                local isSelf = self.IsSelf and self:IsSelf()
                if not isSelf then return end
                local char = F.getLocalChar()
                if not char then return end
                _weaponApplied = false
                if not PERF.matchActive then F.bootstrapMatch(char)
                elseif char.AddGameTimer then
                    char:AddGameTimer(0.25, false, function()
                        local c = F.getLocalChar()
                        if c then F.matchApplyWeaponSkin(c) end
                    end)
                end
            end)
        end
    end)
end

function F.hookVehicleInfoInit()
    pcall(function()
        if DataMgr._AddOutfitVehInfoHooked then return end
        DataMgr._AddOutfitVehInfoHooked = true
        local orig = DataMgr.InitVehicleInfo
        DataMgr.InitVehicleInfo = function(vehicle_info, vst_skin)
            vehicle_info = F.mergeInjectedIntoVehicleSlotList(vehicle_info)
            orig(vehicle_info, vst_skin)
            F.later(0.15, function()
                F.reapplyVehicleSlotsFromConfig()
                F.reapplyHallThemeFromConfig()
                LOBBY.reapplyDone = false
                LOBBY.reapplyScheduled = false
                F.scheduleLobbyReapplyOnce()
            end)
        end
    end)
end

function F.hookVehicleSkinDataInit()
    pcall(function()
        if DataMgr._AddOutfitVehSkinDataHooked then return end
        DataMgr._AddOutfitVehSkinDataHooked = true
        local origInit = DataMgr.InitVehicleSkinData
        DataMgr.InitVehicleSkinData = function(data)
            data = F.mergeInjectedVehicleSkinTable(data)
            origInit(data)
            F.later(0.1, function()
                F.equipVehicleTypesFromConfig(PERSIST.configVehicleSlots)
            end)
        end
        local origUpd = DataMgr.UpdateVehicleSkin
        DataMgr.UpdateVehicleSkin = function(itemSubType, putOnId)
            origUpd(itemSubType, putOnId)
            if not _G.AddOutfitApplyingConfig and F.isInjectedIns(putOnId) then
                F.setLobbyVehicleManual(itemSubType, R.insToRes[putOnId], putOnId)
            end
        end
    end)
    pcall(function()
        local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
        if HallThemeUtils._AddOutfitLobbyVehHooked then return end
        HallThemeUtils._AddOutfitLobbyVehHooked = true
        local orig = HallThemeUtils.ProcPutOnVehicle
        HallThemeUtils.ProcPutOnVehicle = function(putOnItem, bShowVehicle)
            orig(putOnItem, bShowVehicle)
            if not _G.AddOutfitApplyingConfig and putOnItem then
                local ins = tonumber(putOnItem.instid)
                local res = tonumber(putOnItem.res_id)
                if ins and F.isInjectedIns(ins) then
                    F.setLobbyVehicleManual(F.vehicleSubType(res or R.insToRes[ins]), res or R.insToRes[ins], ins)
                end
            end
        end
    end)
end

function F.hookHallTheme()
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        if HT._AddOutfitHallThemeHooked then return end
        HT._AddOutfitHallThemeHooked = true
        local orig = HT.ProcPutOnHallTheme
        HT.ProcPutOnHallTheme = function(putOnItem, putOffItem)
            orig(putOnItem, putOffItem)
            if not _G.AddOutfitApplyingTheme and putOnItem then
                local ins = tonumber(putOnItem.instid)
                local res = tonumber(putOnItem.res_id)
                if ins and F.isInjectedIns(ins) then
                    F.setHallThemeManual(res or R.insToRes[ins], ins)
                end
            end
        end
    end)
end

function F.hookGarageTheme()
    pcall(function()
        local TeamupHandler = require("client.network.Protocol.TeamupHandler")
        local ModuleManager = require("client.module_framework.ModuleManager")
        if not TeamupHandler then return end
        
        -- Hook: Update Từng Slot Xe ở sảnh
        local o_send_update = TeamupHandler.send_update_car_main_page_slot_req
        if o_send_update and not TeamupHandler._AddOutfitGarageUpdateHooked then
            TeamupHandler._AddOutfitGarageUpdateHooked = true
            TeamupHandler.send_update_car_main_page_slot_req = function(slot_id, item_inst_id)
                
                -- [TỐI ƯU FPS - NGỦ ĐÔNG] Nếu đang trong trận thực sự -> Bỏ qua toàn bộ logic Gara Sảnh, trả về game gốc ngay lập tức!
                if F.isInRealMatch() then 
                    return o_send_update(slot_id, item_inst_id) 
                end

                if F.isInjectedIns(tonumber(item_inst_id)) then
                    local resID = R.insToRes[tonumber(item_inst_id)]
                    local GarageThemeSystem = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.GarageThemeSystem)
                    if not GarageThemeSystem then return end

                    GarageThemeSystem.GarageVehicleInfo[slot_id] = {
                        inst_id = tonumber(item_inst_id),
                        res_id = resID
                    }

                    for k, v in pairs(GarageThemeSystem.GarageVehicleInfo) do
                        if k ~= slot_id and v.inst_id == tonumber(item_inst_id) then
                            GarageThemeSystem.GarageVehicleInfo[k] = nil
                        end
                    end

                    pcall(function() GarageThemeSystem:ReportSpecialEffectTlog() end)
                    if EventSystem and EVENTTYPE_LOBBY_THEME and EVENTID_GARAGE_VEHICLE_DATA_CHANGE then
                        EventSystem:postEvent(EVENTTYPE_LOBBY_THEME, EVENTID_GARAGE_VEHICLE_DATA_CHANGE)
                    end

                    local itemCfg = F.cfg(resID)
                    if itemCfg and DataMgr and DataMgr.UpdateVehicleSkin then
                        local subType = itemCfg.ItemSubType or itemCfg.itemSubType
                        DataMgr.UpdateVehicleSkin(subType, tonumber(item_inst_id))
                    end
                    if DataMgr then DataMgr.vst_skin = tonumber(item_inst_id) end
                    
                    pcall(function()
                        local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
                        if HallThemeUtils then
                            if HallThemeUtils.UpdateThemeVehicleShow then HallThemeUtils.UpdateThemeVehicleShow() end
                            if HallThemeUtils.ShowThemeVehicle then HallThemeUtils.ShowThemeVehicle() end
                        end
                    end)
                    return
                end
                return o_send_update(slot_id, item_inst_id)
            end
        end

        -- Hook: Update Hàng loạt xe ở sảnh
        local o_send_batch = TeamupHandler.send_batch_put_on_sportscar_req
        if o_send_batch and not TeamupHandler._AddOutfitGarageBatchHooked then
            TeamupHandler._AddOutfitGarageBatchHooked = true
            TeamupHandler.send_batch_put_on_sportscar_req = function(instid_list)
                
                -- [TỐI ƯU FPS - NGỦ ĐÔNG] Tương tự, chặn đứng khi đang trong trận
                if F.isInRealMatch() then 
                    return o_send_batch(instid_list) 
                end

                if type(instid_list) ~= "table" then
                    return o_send_batch(instid_list)
                end

                local hasInjected = false
                for slot_id, item_inst_id in pairs(instid_list) do
                    if F.isInjectedIns(tonumber(item_inst_id)) then
                        hasInjected = true
                        break
                    end
                end

                if not hasInjected then
                    return o_send_batch(instid_list)
                end

                local GarageThemeSystem = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.GarageThemeSystem)
                if not GarageThemeSystem then return end

                for slot_id, item_inst_id in pairs(instid_list) do
                    local insID = tonumber(item_inst_id)
                    if F.isInjectedIns(insID) then
                        local resID = R.insToRes[insID]
                        if insID ~= 0 and resID then
                            GarageThemeSystem.GarageVehicleInfo[slot_id] = {
                                inst_id = insID,
                                res_id = resID
                            }
                        else
                            GarageThemeSystem.GarageVehicleInfo[slot_id] = nil
                        end
                    end
                end

                pcall(function() GarageThemeSystem:ReportSpecialEffectTlog() end)
                if EventSystem and EVENTTYPE_LOBBY_THEME and EVENTID_GARAGE_VEHICLE_DATA_CHANGE then
                    EventSystem:postEvent(EVENTTYPE_LOBBY_THEME, EVENTID_GARAGE_VEHICLE_DATA_CHANGE)
                end

                local nonInjected = {}
                for slot_id, item_inst_id in pairs(instid_list) do
                    if not F.isInjectedIns(tonumber(item_inst_id)) then
                        nonInjected[slot_id] = item_inst_id
                    end
                end
                if next(nonInjected) then
                    return o_send_batch(nonInjected)
                end
            end
        end
    end)
end

function F.hookEnterGame()
    if _G.AddOutfitEnterGameHooked then return end
    _G.AddOutfitEnterGameHooked = true
    pcall(function()
        if EventSystem and EventSystem.registEvent and EVENTTYPE_LOBBY and EVENTID_ENTER_GAME_BEGIN then
            EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_ENTER_GAME_BEGIN, function()
                F.perfInvalidateLobby()
                F.syncWeaponCacheFromLobby(true)
                F.reapplyVehicleSlotsFromConfig(true)
                F.reapplyHallThemeFromConfig(true)
                pcall(F.applyVehicleSkinsToPC)
                F.stopMatchWatcher()
                _bootstrapNotified = false
            end)
        end
    end)
end

function F.afterInjectApply(firstTime)
    F.mergeInjectedArmorySkins()
    F.cleanArmoryPollution()
    if firstTime then
        F.refreshWardrobeOnce()
        F.persistApplyLoaded()
        F.hookGarageTheme()
        F.syncLobbyVehicleResFromIns()
        F.reapplyVehicleSlotsFromConfig(true)
        F.reapplyHallThemeFromConfig(true)
        F.reapplyWeaponsFromConfig()
        F.scheduleLobbyReapplyOnce()
    else
        F.reapplyWeaponsFromConfig()
    end
end



function F.start()
    if not _G._AYE_ENABLE_LEGACY_ADDOUTFIT then return false end
    F.restorePufferHooks()
    F.buildSkinMappings()
    if not _G.AddOutfitPersistLoaded then
        _G.AddOutfitPersistLoaded = true
        F.persistLoadFromDisk()
    end
    F.applyPersistSlotsToCache()
    F.syncGlobalWearSkins()
    
    _G.apply_vehicle_skin = F.matchApplyVehicleSkin
    _G.skinIdMappings = _G.AddOutfitSkinIdMappings
    
    F.hookDepotInit()
    F.hookWardrobeData()
    F.hookPageFilter()
    F.hookArmory()
    F.hookGunSkinId()
    F.hookPutOn()
    F.hookPutDown()
    F.hookVehicles()
    F.hookAirborneClick()
    F.hookVehicleInfoInit()
    F.hookVehicleSkinDataInit()
    F.hookHallTheme()
    F.hookWeaponWear()
    F.hookNotice()
    F.hookAvatarValid()
    F.hookPutOnRsp()
    F.hookAirborneCache()
    F.hookLobbyWeaponCache()
    F.hookLobbySwipePersistence()
    F.hookWardrobePutOnReq()
    F.hookWardrobeWearClicks()
    F.hookMatchAvatar()
    F.hookEquipmentRectify()
    F.hookWeaponSpawn()
    F.hookEnterGame()

-- ==============================================================================
-- [THÊM MỚI] LOGIC KILL MESSENGER, DEADBOX, BỘ ĐẾM KILL & ICON TỪ CODE MẪU
-- ==============================================================================
local function decodeExpand(expandContent)
    local ok, exp = pcall(function() return slua.LuaArchiverDecode(LuaStateWrapper, expandContent) or {} end)
    return ok and exp or {}
end

local function encodeExpand(exp)
    return slua.LuaArchiverEncode(LuaStateWrapper, exp or {})
end

local _cachedMyName = nil
local function isMyKill(data)
    if not data then return false end
    if data.bIamCauser then return true end
    -- Tối ưu: Chỉ lấy tên 1 lần duy nhất, tránh gọi C++ SLUA hàng ngàn lần
    if not _cachedMyName then
        local hud = slua_GameFrontendHUD
        if hud then
            local pc = hud:GetPlayerController()
            if slua.isValid(pc) then
                local ch = pc:GetPlayerCharacterSafety()
                if slua.isValid(ch) then _cachedMyName = ch:GetPlayerNameSafety() end
            end
        end
    end
    if not _cachedMyName or _cachedMyName == "" then return false end
    return data.Causer == _cachedMyName or data.CauserRealPlayerName == _cachedMyName or data.CauserPlayerName == _cachedMyName
end

local function getCurrentWeaponSkinID()
    -- [ĐÃ FIX] Lấy chính xác Skin ID của cây súng ĐANG CẦM TRÊN TAY để tránh hiện nhầm Kill Message
    local hud = slua_GameFrontendHUD
    if not hud then return 0 end
    local pc = hud:GetPlayerController()
    if not slua.isValid(pc) then return 0 end
    local ch = pc:GetPlayerCharacterSafety()
    if not slua.isValid(ch) then return 0 end
    
    local currWeapon = ch:GetCurrentWeapon()
    if slua.isValid(currWeapon) and currWeapon.synData then
        local currentSkinID = 0
        pcall(function()
            local synDataRef = slua.IndexReference(currWeapon.synData:Get(7), "defineID")
            local skinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
            
            -- Chỉ xuất Kill Message nếu súng trên tay thực sự là súng VIP (ID > 1000000)
            if skinID > 1000000 then 
                currentSkinID = skinID
            end
        end)
        return currentSkinID
    end
    return 0
end

local _downloadedAssetsCache = {}
local function downloadTeamAssets(skinID)
    if not skinID or skinID == 0 or skinID == 69 then return end
    -- Tối ưu: Chỉ tải 1 lần duy nhất mỗi skin, tránh spam băng thông và CPU
    if _downloadedAssetsCache[skinID] then return end
    _downloadedAssetsCache[skinID] = true

    pcall(function()
        local PufferManager = require("client.slua.logic.download.puffer.puffer_manager")
        local PufferConst = require("client.slua.logic.download.puffer_const")
        PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {skinID})
        
        local cfg = CDataTable.GetTableData("TeamKillBroadcast", skinID)
        if cfg then
            if cfg.EffectPath and cfg.EffectPath ~= "" then
                PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {cfg.EffectPath})
            end
            if cfg.BgPath and cfg.BgPath ~= "" then
                PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {cfg.BgPath})
            end
        end
    end)
end

local function patchTeamKill(messageData)
    if not _G.LexusConfig.KillMessage then return messageData end -- [CHẶN NẾU TẮT CÔNG TẮC]
    if not messageData or not isMyKill(messageData) then return messageData end
    local currentSkinID = getCurrentWeaponSkinID()
    if not currentSkinID or currentSkinID == 0 or currentSkinID == 69 then return messageData end
    local broadcastCfg = CDataTable.GetTableData("TeamKillBroadcast", currentSkinID)
    if not broadcastCfg or (not broadcastCfg.BgPath and not broadcastCfg.EffectPath) then return messageData end
    pcall(function()
        local exp = decodeExpand(messageData.ExpandDataContent)
        exp.CauserWeaponAvatarID = currentSkinID
        messageData.ExpandDataContent = encodeExpand(exp)
        messageData.bShowBottomBothSidesKillInfo = true
        messageData.bIamCauser = true
        downloadTeamAssets(currentSkinID)
    end)
    return messageData
end

local function installTeamBroadcastHooks()
    local function wrapCopy(mod, tag)
        if not mod then return end
        local impl2 = mod.__inner_impl or mod
        if not impl2 or not impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable then return end
        local key = "__teamKillCopy_" .. tag
        if not impl2[key] then impl2[key] = impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable end
        local O_Copy = impl2[key]
        impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable = function(self, messageData)
            local copied = O_Copy(self, messageData)
            
            -- [TỐI ƯU TUYỆT ĐỐI] Nếu tắt Kill Message -> Bỏ qua toàn bộ logic bên dưới, trả về nguyên bản của game luôn.
            if not _G.LexusConfig.KillMessage then return copied end
            
            local ok2, result = pcall(function() return patchTeamKill(copied) end)
            if ok2 then return result end
            return copied
        end
    end
    pcall(function() wrapCopy(require("GameLua.Mod.BaseMod.Client.BattleKillBroadcast.BattleKillBroadcastSubSystem"), "base") end)
    pcall(function() wrapCopy(require("GameLua.Mod.SingleTraining.Client.BattleKillBroadcast.BattleKillBroadcastSubSystem"), "training") end)
end

-- Khởi tạo hệ thống Kill Count
_G.killCountInfo = {
    [101001] = 0000, [101004] = 0000, [101003] = 0000, [103001] = 0000,
    [102001] = 0000, [105001] = 0000, [102002] = 0000, [103002] = 0000
}

function _G.saveKillCountToFile()
    -- Đã làm rỗng hàm lưu file để chống Drop FPS
end

function _G.loadKillCountFromFile()
    -- Đã làm rỗng hàm đọc file để chống Drop FPS
end

function _G.addKill(weaponID, count)
    if not weaponID or not count then return end
    _G.killCountInfo[weaponID] = (_G.killCountInfo[weaponID] or 0) + count
    _G.saveKillCountToFile()
end

function _G.getKills(weaponID) return weaponID and _G.killCountInfo[weaponID] or 0 end

-- Hook Deadbox (Tạo Hòm Xác) và KillInfo
pcall(function()
    local SKillInfo = require("GameLua.Mod.BaseMod.Client.KillInfoTips.KillInfo")
    local SKillInfoModuleManager = require("client.module_framework.ModuleManager")
    local UEnums = _ENV.UEnums
    local ECharacterHealthStatus = import("ECharacterHealthStatus")
    
    if SKillInfo and SKillInfo.__inner_impl and SKillInfo.__inner_impl.FileItem then
        local O_FileItem = SKillInfo.__inner_impl.FileItem
        SKillInfo.__inner_impl.FileItem = function(self, DamageRecordData)
            if not self or not DamageRecordData then return end

            -- [TỐI ƯU TUYỆT ĐỐI] Tắt cả 3 chức năng -> Trả về game gốc ngay lập tức, siêu nhẹ
            if not _G.LexusConfig.SkinDeadBox and not _G.LexusConfig.KillCountUI and not _G.LexusConfig.KillMessage then
                return O_FileItem(self, DamageRecordData)
            end

            local LogicKillCounter = SKillInfoModuleManager.GetModule(SKillInfoModuleManager.CommonModuleConfig.LogicKillCounter)
            if not LogicKillCounter then return O_FileItem(self, DamageRecordData) end

            local uCharacter = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController() and slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            if not uCharacter or not slua.isValid(uCharacter) then return O_FileItem(self, DamageRecordData) end

            local SelfName = uCharacter:GetPlayerNameSafety()
            local bIsCauser = DamageRecordData.Causer == SelfName

            if bIsCauser then
                if DamageRecordData.DamageType == UEnums.DamageType.VehicleDamage then
                    if _G.LexusConfig.SkinDeadBox or _G.LexusConfig.KillMessage then 
                        local carSkinID = _G.CurrentEquipVehicleID or 0
                        if carSkinID ~= 0 then
                            local ExpandData = slua.LuaArchiverDecode(LuaStateWrapper, DamageRecordData.ExpandDataContent) or {}
                            ExpandData.CauserVehicleSkinID = carSkinID
                            if _G.LexusConfig.KillMessage then -- CHỈ BẬT MỚI ÉP SKIN LÊN KILL FEED
                                self:ChangeInfoBgByWeaponAvatarIDLua(carSkinID)
                                DamageRecordData.CauserWeaponAvatarID = carSkinID
                                DamageRecordData.CauserClothAvatarID = _G.SuitSkin or 0
                            end
                            DamageRecordData.ExpandDataContent = slua.LuaArchiverEncode(LuaStateWrapper, ExpandData)
                        end
                    end
                elseif DamageRecordData.CauserWeaponAvatarID ~= 69 and DamageRecordData.CauserClothAvatarID ~= 69 then
                    local currWeapon = uCharacter:GetCurrentWeapon()
                    if currWeapon and slua.isValid(currWeapon) then
                        local defineID = currWeapon:GetItemDefineID()
                        local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                        if DefineID ~= 0 then
                            local ExpandData = slua.LuaArchiverDecode(LuaStateWrapper, DamageRecordData.ExpandDataContent) or {}
                            local hasChanged = false

                            local SupportKillCounter = LogicKillCounter:GetBaseKillCounterIdByWeaponId(DefineID)
                            if SupportKillCounter and DamageRecordData.ResultHealthStatus == ECharacterHealthStatus.FinishedLastBreath then
                                local synDataRef = slua.IndexReference(currWeapon.synData:Get(7), "defineID")
                                local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                                
                                -- [TỐI ƯU FPS] Súng Mod luôn có ID lớn hơn 1.000.000 (Ví dụ M4 Băng: 1101004046)
                                if SkinID > 1000000 then 
                                    if _G.LexusConfig.KillCountUI then 
                                        ExpandData.KillCounterItemId = DefineID
                                        ExpandData.KillCounterNum = (ExpandData.KillCounterNum or 0) + 1
                                        _G.addKill(DefineID, 1)
                                        hasChanged = true
                                    end
                                    if _G.LexusConfig.SkinDeadBox then 
                                        _G.NeedCheckDeadBoxTimer = 5 
                                        hasChanged = true
                                    end
                                end
                            end

                            if hasChanged or _G.LexusConfig.KillMessage then
                                _G.UpdateMyKillCounter = true
                                if _G.LexusConfig.KillMessage then -- CHỈ BẬT MỚI THAY ĐỔI GÓI TIN ĐỂ HIỆN TRÊN TOP
                                    local synData = currWeapon.synData
                                    if synData and slua.isValid(synData) then
                                        local weaponDefineID = slua.IndexReference(synData:Get(7), "defineID")
                                        if weaponDefineID and slua.isValid(weaponDefineID) then
                                            DamageRecordData.CauserWeaponAvatarID = weaponDefineID.TypeSpecificID
                                        end
                                    end
                                    DamageRecordData.CauserClothAvatarID = _G.SuitSkin or 0
                                end
                                DamageRecordData.ExpandDataContent = slua.LuaArchiverEncode(LuaStateWrapper, ExpandData)
                            end
                        end
                    end
                end
            end
            O_FileItem(self, DamageRecordData)
        end
    end
end)

-- Hook UI Kill Counter (Cập nhật số đếm & Icon trên màn hình)
pcall(function()
    local MyMainKillCounter = require("GameLua.Mod.BaseMod.Client.KillCounter.MainKillCounter")
    local MyKillCountSubSystem = require("GameLua.Mod.BaseMod.Client.KillCounter.KillCounterUISubsystem")
    local MyMainWeaponInfoItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.MainWeaponInfoItemUI")
    local MyMainWeaponKillCounter = require("GameLua.Mod.BaseMod.Client.KillCounter.MainWeaponKillCounter")
    local SlotBase = require("GameLua.Mod.BaseMod.Client.MainControlUI.SwitchWeaponSlotMode2")
    local SubsystemMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
    local UIManager = require("client.slua_ui_framework.manager")
    local ModuleManager = require("client.module_framework.ModuleManager")

    if MyKillCountSubSystem and MyKillCountSubSystem.__inner_impl then
        _G.OurkillCountSystem = MyKillCountSubSystem.__inner_impl
        
        local o_OnRefreshUI = MyMainKillCounter.__inner_impl.OnRefreshUI
        MyMainKillCounter.__inner_impl.OnRefreshUI = function(self, _, _, UID)
            if not _G.LexusConfig.KillCountUI then return end -- CHẶN KHI TẮT
            local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
            local curEquipedKillCounter = LogicKillCounter:GetEquipedKillCounterId(6114302174, self.WeaponID)
            local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            local currweapon = uCharacter:GetCurrentWeapon()
            if currweapon ~= nil then
                local defineID = currweapon:GetItemDefineID()
                local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                local synDataRef = slua.IndexReference(currweapon.synData:Get(7), "defineID")
                local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                self.KillCounterItem:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), SkinID)
            end
        end

        MyKillCountSubSystem.__inner_impl.CheckSupportKCUI = function(self) return _G.LexusConfig.KillCountUI end

        local o_UpdateMainKillCounterUI = MyKillCountSubSystem.__inner_impl.UpdateMainKillCounterUI
        MyKillCountSubSystem.__inner_impl.UpdateMainKillCounterUI = function(self, bShow, WeaponID, AvatarID)
            -- [TỐI ƯU TUYỆT ĐỐI] Bóp nghẹt ngay lệnh gọi UI của Game nếu đang tắt, CHỐNG CHỚP (FLASH)
            if not _G.LexusConfig.KillCountUI then
                o_UpdateMainKillCounterUI(self, false, WeaponID, AvatarID) -- Ép tham số False
                local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
                if MainKillCounter then UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter) end
                return
            end

            o_UpdateMainKillCounterUI(self, bShow, WeaponID, AvatarID)
            local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
            local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            local currweapon = uCharacter:GetCurrentWeapon()
         
            if not bShow and MainKillCounter then
                UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
            elseif bShow and currweapon ~= nil then
                local DefineID = currweapon:GetItemDefineID().TypeSpecificID
                local currentEquipAvatrid = slua.IndexReference(currweapon.synData:Get(7), "defineID").TypeSpecificID
                local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
                local SupportKillCounter = LogicKillCounter:GetBaseKillCounterIdByWeaponId(DefineID)
                
                local curEquipedKillCounter = LogicKillCounter:GetEquipedKillCounterId(6114302174, currentEquipAvatrid)
                
                -- [TỐI ƯU FPS] NHẬN DIỆN SÚNG MOD: Súng thường ID < 1.000.000, Súng Mod ID > 1.000.000
                local isModdedSkin = (currentEquipAvatrid and currentEquipAvatrid > 1000000)
                
                -- Đóng UI nếu là súng lục, dao, CHẢO hoặc SÚNG THƯỜNG KHÔNG CÓ SKIN
                if (SupportKillCounter == nil or not isModdedSkin) then
                    if MainKillCounter then
                        UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
                    end
                else
                    -- Hiện UI nếu là súng Mod (Dù curEquipedKillCounter có trả về nil do server không nhận diện được)
                    if not MainKillCounter then
                        UIManager.ShowUI(UIManager.UI_Config_InGame.MainKillCounter, DefineID, currentEquipAvatrid)
                        MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
                        if MainKillCounter then
                            MainKillCounter:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), currentEquipAvatrid)
                        end
                    else
                        MainKillCounter:UpdateWeaponID(DefineID, currentEquipAvatrid)
                        MainKillCounter:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), currentEquipAvatrid)
                    end
                end
            end
        end

        local o_CheckNeedMainKillCounterUI = MyKillCountSubSystem.__inner_impl.CheckNeedMainKillCounterUI
        MyKillCountSubSystem.__inner_impl.CheckNeedMainKillCounterUI = function(self, Weapon, PlayerID)
            if not _G.LexusConfig.KillCountUI then return end -- CHẶN KHI TẮT
            local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            local currweapon = uCharacter:GetCurrentWeapon()
            if currweapon ~= nil then
                local defineID = currweapon:GetItemDefineID()
                local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                local synDataRef = slua.IndexReference(currweapon.synData:Get(7), "defineID")
                local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                self:UpdateMainKillCounterUI(true, DefineID, SkinID)
            end
        end
    end
end)

-- Vòng lặp Updater (Đã tối ưu Cache: Chỉ Update UI khi đổi súng hoặc có mạng Kill)
local _lastKCWeaponID = 0
local _lastKCSkinID = 0

_G.GameAvatarHandlerkillcounter = function()
    local UIManager = require("client.slua_ui_framework.manager")
    
    if not _G.LexusConfig.KillCountUI then
        local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
        if MainKillCounter then UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter) end
        return 
    end

    local PlayerController = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
    if not PlayerController or not slua.isValid(PlayerController) then return end
    
    local uCharacter = PlayerController:GetPlayerCharacterSafety()
    if not uCharacter or not slua.isValid(uCharacter) then return end
    
    local currweapon = uCharacter:GetCurrentWeapon()
    if currweapon and slua.isValid(currweapon) then
        -- Lấy DefineID an toàn, không tạo rác RAM
        local defineIDObj = currweapon:GetItemDefineID()
        local currentWeaponID = (defineIDObj and slua.isValid(defineIDObj)) and defineIDObj.TypeSpecificID or 0
        
        -- Lấy Skin ID từ Cache của hệ thống Skin V7.5 (Cực nhẹ, không gọi SLUA)
        local currentSkinID = 0
        if _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[currentWeaponID] then
            currentSkinID = _G.AddOutfitLastAppliedSkin[currentWeaponID]
        end

        -- TỐI ƯU CỰC ĐỘ: Chỉ gửi lệnh cập nhật UI nếu MỚI ĐỔI SÚNG hoặc MỚI GIẾT NGƯỜI
        if _G.UpdateMyKillCounter or currentWeaponID ~= _lastKCWeaponID or currentSkinID ~= _lastKCSkinID then
            _lastKCWeaponID = currentWeaponID
            _lastKCSkinID = currentSkinID
            _G.UpdateMyKillCounter = false
            
            if _G.OurkillCountSystem then
                _G.OurkillCountSystem:UpdateMainKillCounterUI(true, currentWeaponID, currentSkinID)
            end
        end
    else
        _lastKCWeaponID = 0
        _lastKCSkinID = 0
        local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
        if MainKillCounter then UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter) end
    end
end

local function LobbyTickSetup()
    if not _G.CounterUpdated then
        _G.CounterUpdated = true
        _G.loadKillCountFromFile()
    end
    -- ĐÃ XÓA LOGIC QUÉT FILE translateec.conf LIÊN TỤC GÂY LAG
end

-- Kích hoạt Hooks và Loop
pcall(function()
    installTeamBroadcastHooks()
    LobbyTickSetup() -- Chỉ gọi đọc file 1 lần duy nhất khi vào game, không lặp lại nữa
    
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
        ticker.AddTimerLoop(0, _G.GameAvatarHandlerkillcounter, -1, 0.5)
        -- ĐÃ XÓA VÒNG LẶP ĐỌC FILE 0.4 GIÂY ĐỂ TRÁNH DROP FPS
    end
end)
-- ==============================================================================

    if _G.LexusConfig and _G.LexusConfig.ModSkin == true then
        F.startVehicleSkinTicker()
    end
    if _G.LexusConfig and _G.LexusConfig.ModSkin == true and not _G.AddOutfitVehInitTimers then
        _G.AddOutfitVehInitTimers = true
        F.later(1.5, function() pcall(F.applyVehicleSkinsToPC) end)
        F.later(4.0, function() pcall(F.applyVehicleSkinsToPC) end)
    end

    pcall(function()
        if F.isInRealMatch() then
            local char = F.getLocalChar()
            if char then
                F.bootstrapMatch(char)
            end
        end
    end)

    local firstLobby = not _G.AddOutfitLobbyInitDone
    if F.injectAll() then
        if firstLobby then _G.AddOutfitLobbyInitDone = true end
        F.afterInjectApply(firstLobby)
        return
    end
    local tries = 0
    local function retry()
        tries = tries + 1
        if F.injectAll() then
            local ft = not _G.AddOutfitLobbyInitDone
            if ft then _G.AddOutfitLobbyInitDone = true end
            F.afterInjectApply(ft)
            return
        end
        if tries < INJECT_RETRY_MAX then F.later(INJECT_RETRY_SEC, retry) end
    end
    F.later(INJECT_RETRY_SEC, retry)
end

_G.AddOutfit = F
if _G.LexusConfig and _G.LexusConfig.ModSkin == true then
    F.start()
end

-- [FIX VIP] HỆ THỐNG TỰ ĐỘNG KHÔI PHỤC SKIN Ở SẢNH KHI VỪA MỞ GAME
_G.AddOutfitLobbyRestored = false

local function AutoRestoreLobbySkin()
    if not _G._AYE_ENABLE_LEGACY_ADDOUTFIT then return end
    if not (_G.LexusConfig and _G.LexusConfig.ModSkin == true) then return end
    if _G.AddOutfitLobbyRestored then return end
    
    -- [CỜ NGỦ ĐÔNG LOBBY]: Nếu đã leo lên máy bay vào trận -> Ngủ luôn, không đọc file Sảnh nữa!
    if _G.AddOutfit and _G.AddOutfit.isInRealMatch() then return end
    
    pcall(function()
        if GameStatus and GameStatus.IsInLobbyOrMainCity and GameStatus.IsInLobbyOrMainCity() then
            -- Chờ DataMgr tải xong UID của nhân vật (Tránh lỗi load sớm quá bị tịt)
            if DataMgr and DataMgr.roleData and DataMgr.roleData.uid then
                local LMC = require("client.slua.logic.lobby.Main.Lobby_Main_Control")
                if LMC and LMC.GetCurPage then
                    if _G.AddOutfit and _G.AddOutfit.reapplyLobbyEquipped then
                        -- Bắn liên hoàn lệnh: Đọc File -> Gán Data -> Vẽ lên nhân vật
                        _G.AddOutfit.persistLoadFromDisk() 
                        _G.AddOutfit.persistApplyLoaded() 
                        _G.AddOutfit.reapplyLobbyEquipped() 
                        
                        -- Chốt cờ đã hoàn thành
                        _G.AddOutfitLobbyRestored = true
                    end
                end
            end
        end
    end)
end

-- Chạy ngầm 1 giây / lần lúc vừa vô game, load xong là tự động ngưng
if _G._AYE_ENABLE_LEGACY_ADDOUTFIT then
pcall(function()
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
        ticker.AddTimerLoop(0, AutoRestoreLobbySkin, -1, 1.0)
    end
end)
end
-- ==============================================================================
-- ================= KẾT THÚC CORE ADD-OUTFIT V7.5 (HỆ THỐNG SKIN) ==============
-- ==============================================================================

-- ==============================================================================
-- ================= KẾT THÚC CORE ADD-OUTFIT V7.5 (HỆ THỐNG SKIN) ==============
-- ==============================================================================

-- ==============================================================================

-- Optional emote-unlock code removed.
-- ============================================================
-- ============================================================
-- AUTO FEEDBACK SYSTEM (Telegram) - ALL RANKS SUPPORTED
-- ============================================================
-- Автоматическое создание и отправка скриншотов удалены.
-- ============================================================
-- ⚡ MISSING BYPASSES PACK — AUTO-RUN ON FILE LOAD
-- ============================================================================
local function InstallMissingBypasses()
    if _G.__MISSING_BYPASSES_LOADED then return end
    _G.__MISSING_BYPASSES_LOADED = true

    local nop = function() end
    local retTrue = function() return true end
    local retFalse = function() return false end
    local retZero = function() return 0 end
    local retEmpty = function() return {} end
    local retEmptyStr = function() return "" end

    local function safeRequire(path)
        local ok, mod = pcall(require, path)
        return ok and mod or nil
    end

    local function tryImport(name)
        local ok, lib = pcall(import, name)
        return ok and lib or nil
    end

    -- 1. SCREENSHOT BLOCK
    pcall(function()
        local SS1 = tryImport("ScreenshotMaker")
        local SS2 = tryImport("ScreenshotMTDer")
        for _, SS in ipairs({SS1, SS2}) do
            if SS then
                SS.MakePicture = function() return "" end
                SS.ReMakePicture = function() return "" end
                SS.HasCaptured = retTrue
                SS.TakeScreenshot = nop
                SS.MTDePicture = function() return "" end
                SS.ReMTDePicture = function() return "" end
            end
        end
    end)

    -- 2. REPLAY / SPECTATE BLOCK
    pcall(function()
        local SR = safeRequire("GameLua.Mod.BaseMod.Common.Subsystem.SpectateAndReplaySubsystem")
        if SR then
            SR.RequestGotoSpectatingImp = nop
            SR.RequestGotoSpectating = nop
        end
        local AIR = safeRequire("GameLua.ExtraModule.MLAI.Client.AIReplaySubsystem")
        if AIR then
            AIR.ReportAllPlayerInfo = nop
            AIR.ReportFrameData = nop
            AIR.ReportPlayerInput = nop
        end
        local LogicReportReplay = package.loaded["client.slua.logic.replay.logic_report_replay"]
        if LogicReportReplay then
            LogicReportReplay.ReportReplay = nop
            LogicReportReplay.SendReportReq = nop
            LogicReportReplay.UploadReplay = nop
        end
        local ReplayUI = tryImport("ReplayUI")
        if ReplayUI and ReplayUI.ShowReportButton then ReplayUI.ShowReportButton = nop end
    end)

    -- 3. HIT VERIFY / SHOOT VERIFY BLOCK (aggressive only)
    if _G.Aye641EnableAggressiveBypasses == true then
        pcall(function()
            local SV = safeRequire("GameLua.Dev.Subsystem.ShootVerifySubSystemClient")
            if SV then
                SV.OnShootVerifyFailed = nop
                SV.SendVerifyData = nop
                SV.ReportBulletHit = nop
                SV.UploadHitInfo = nop
                SV.VerifyShot = retTrue
            end
            if _G.BulletHitInfoUploadData then
                _G.BulletHitInfoUploadData.Report = nop
                _G.BulletHitInfoUploadData.Send = nop
                _G.BulletHitInfoUploadData.Upload = nop
            end
        end)
    end

    -- 4. BEHAVIOR / AFK BLOCK
    pcall(function()
        local BS = safeRequire("GameLua.Mod.Escape.Gameplay.Subsystem.BehaviorScoreSubsystem")
        if BS then
            BS.OnHandleBehaviorScore = nop
            BS.AIPerceptionScore = nop
            BS.ReportBehavior = nop
            BS.CalcFinalScore = retZero
        end
        local AFK = safeRequire("GameLua.Mod.BaseMod.DS.Security.AFKReportorSubsystem")
        if AFK then
            AFK.HandleEnterFighting = nop
            AFK.InitializePlayerInputInfo = nop
            AFK.AddOneAFKInfo = nop
            AFK.SetPlayerAFKState = nop
            AFK.ResetPlayerInputInfo = nop
            AFK.PlayerHaveAction = nop
        end
        local TDMAFK = safeRequire("GameLua.Mod.TDM.Gameplay.Subsystem.TDMAFKReportorSubsystem")
        if TDMAFK then
            TDMAFK.SendAFKTips = nop
            TDMAFK.OnHandleLostConnection = nop
        end
    end)

    -- 5. VOICE / CHAT REPORT BLOCK
    pcall(function()
        local VR = package.loaded["client.slua.logic.chat_voice.logic_chat_voice_report"]
        if VR then
            VR.ReportVoiceData = nop
            VR.ReportVoiceText = nop
        end
        local VD = package.loaded["client.slua.logic.chat_voice.logic_chat_voice_doctor"]
        if VD then
            VD.UploadVoiceLog = nop
            VD.UploadVoiceException = nop
        end
    end)

    -- 6. BAN HANDLER BLOCK
    pcall(function()
        local BanLogic = package.loaded["client.slua.logic.ban.ClientBanLogic"]
        if BanLogic then
            BanLogic.OnSyncBanInfo = nop
            BanLogic.OnVoiceBanNotify = nop
            BanLogic.OnRealTimeVoiceBanNotify = nop
            BanLogic.OnVoiceBanSuccess = nop
            BanLogic.OnSyncMicSuspicious = nop
            BanLogic.OnNotifyWarningTips = nop
            BanLogic.ReqBanInfo = nop
        end
        local BanUtil = package.loaded["client.common.ban_util"] or _G.ban_util
        if BanUtil then
            BanUtil.CheckBanStatus = retFalse
            BanUtil.GetBanTime = retZero
            BanUtil.IsBanForever = retFalse
        end
        local TTBan = package.loaded["client.logic.login.logic_tt_ban"] or _G.logic_tt_ban
        if TTBan then TTBan.CheckIfCanCreateRole = nop end
        local GodzillaBan = package.loaded["client.network.Protocol.GodzillaBanHandler"]
        if GodzillaBan then
            GodzillaBan.send_godzilla_ban_req = nop
            GodzillaBan.send_godzilla_unban_req = nop
        end
        local AR = package.loaded["client.network.Protocol.AccessRestrictionHandler"]
        if AR then
            AR.send_access_restriction_req = nop
            AR.send_access_restriction_notify = nop
            AR.on_player_cheat_state_notify = nop
        end
    end)

    -- 7. COMPLIANCE / GDPR BLOCK
    pcall(function()
        local DA = package.loaded["client.slua.logic.gdpr.logic_deleteaccount"]
        if DA then
            DA.ForceDeleteAccount = retFalse
            DA.OnReceiveDeleteNotify = nop
        end
        local CU = package.loaded["client.slua.logic.gdpr.compliance_util"]
        if CU then CU.CheckCompliance = nop end
        local AA = package.loaded["client.network.Protocol.AntiaddctionHandler"]
        if AA then
            AA.send_anti_addiction_req = nop
            AA.send_anti_addiction_notify = nop
        end
    end)

    -- 8. EMULATOR DETECTION BLOCK
    pcall(function()
        local EH = package.loaded["client.network.Protocol.EmulatorHandler"]
        if EH then EH.send_emulator_info = nop end
        local ES = package.loaded["client.logic.login.emulator_scanner"]
        if ES then
            ES.StartScan = nop
            ES.GetScanResult = retFalse
            ES.ReportScanResult = nop
        end
        local LV = package.loaded["client.network.Protocol.LoginVerifyHandler"]
        if LV then
            LV.send_login_verify_req = nop
            LV.send_device_verify_req = nop
        end
    end)

    -- 9. VOD / BATTLE REPORT / TLOG BLOCK
    pcall(function()
        local BR = package.loaded["client.network.Protocol.BattleReportHandler"]
        if BR then
            BR.send_battle_report = nop
            BR.send_battle_result = nop
            BR.send_vod_game_report_req = nop
            BR.send_get_game_report_req = nop
            BR.send_batch_get_game_report_req = nop
        end
        local CE = package.loaded["client.network.Protocol.ClientErrorReportHandler"]
        if CE then
            CE.send_client_error_report = nop
            CE.send_client_crash_report = nop
            CE.send_client_tools_batch_report_req = nop
        end
        local CT = package.loaded["client.network.Protocol.ClientTlogHandler"]
        if CT then
            for k, v in pairs(CT) do
                if type(v) == "function" and (k:find("send") or k:find("report") or k:find("log")) then
                    pcall(function() CT[k] = nop end)
                end
            end
        end
        local PR = package.loaded["client.network.Protocol.LobbyPingReportHandler"]
        if PR then
            PR.send_lobby_ping_report = nop
            PR.send_ingame_ping_report = nop
        end
        local BH = package.loaded["client.network.Protocol.BugHandler"]
        if BH then
            BH.send_report_bug_info = nop
            BH.send_report_bug_feedback = nop
        end
    end)

    -- 10. AVATAR EXCEPTION BLOCK
    pcall(function()
        local Puffer = package.loaded["client.slua.logic.download.report.puffer_tlog"]
        if Puffer then
            Puffer.ReportEvent = nop
            Puffer.ReportDownloadResult = nop
            Puffer.ReportODPTDError = nop
            Puffer.ReportSkinError = nop
        end
        local AU = package.loaded["AvatarUtils"] or _G.AvatarUtils
        if AU then
            AU.CheckIsWeaponInBlackList = retFalse
            AU.IsValidAvatar = retTrue
            AU.CheckAvatarIntegrity = retTrue
            AU.ReportInvalidAvatar = nop
        end
    end)

    -- 11. CREATIVE / TD MODE BLOCK
    pcall(function()
        local CD = safeRequire("GameLua.Mod.CreativeBase.Gameplay.Subsystem.CreativeModeDeathRecordSubsystem")
        if CD then CD.OnPlayerKilled = nop end
        local CDD = safeRequire("GameLua.Mod.CreativeBase.Gameplay.Subsystem.CreativeDevDebugSubsystem")
        if CDD then CDD.IsDebugPanelEnalbedCli = nop end
        local DSActive = safeRequire("GameLua.Mod.PlanBT.Gameplay.Subsystem.DSActiveSubsystem")
        if DSActive then
            DSActive.DelayKickOutPlayer = nop
            DSActive.ActiveKickNotify = nop
        end
    end)

    -- 12. HTTP BLACKLIST (DELEGATED TO SURGICAL INSTALLUNIFIEDSECURITYBYPASS; DO NOT RETURN NIL OR BLOCK GAME/GCLOUD/TSS HEARTBEATS)
    pcall(function()
        if not _G.__UNIFIED_SEC_BYPASS_LOADED and _G.WHABypass and _G.WHABypass.Init then
            _G.WHABypass.Init()
        end
    end)

    -- 13. TSS SDK / MEMORY / KERNEL SPOOF
    pcall(function()
        local Tss = _G.TssSdk
        if Tss then
            if Tss.VerifyFileSignature then Tss.VerifyFileSignature = retTrue end
            if Tss.CheckIntegrity then Tss.CheckIntegrity = retTrue end
            if Tss.ScanMemory then Tss.ScanMemory = function() return true, {} end end
            if Tss.IsEmulator then Tss.IsEmulator = retFalse end
            if Tss.CheckKernel then Tss.CheckKernel = function() return true, {status="verified", tampered=false} end end
            if Tss.VerifyBoot then Tss.VerifyBoot = function() return true, {locked=true, verified=true} end end
            if Tss.GetModuleHash then Tss.GetModuleHash = function() return "82918E1FE1BE4186CFD2F1286951B2A0" end end
            if Tss.VerifyModule then Tss.VerifyModule = retTrue end
            if Tss.ScanProcess then Tss.ScanProcess = retEmpty end
        end
        local K32 = tryImport("Kernel32")
        if K32 then
            K32.IsDebuggerPresent = retFalse
            K32.CheckRemoteDebuggerPresent = retFalse
        end
        if rawget(_G, "IsDebuggerPresent") then _G.IsDebuggerPresent = retFalse end
        -- Keep debug.getinfo intact so slua/LuaJIT stack & error handlers don't trip CrashSight
        if jit and jit.attach then jit.attach(function() end, "bc") end
    end)

    -- 14. KILL / CIRCLE FLOW BLOCK
    pcall(function()
        local flows = {"ClientSecMrpcsFlow","MrpcsFlow","MrpcsData","ClientCircleFlowSubsystem",
                       "ClientKillFlowSubsystem","ClientSecPlayerKillFlow"}
        for _, name in ipairs(flows) do
            local mod = package.loaded[name] or _G[name]
            if mod then
                for k, v in pairs(mod) do
                    if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Flow") or k:find("Record") or k:find("Process")) then
                        pcall(function() mod[k] = nop end)
                    end
                end
            end
        end
        local cc = safeRequire("GameLua.Mod.BaseMod.Client.Security.ClientCircleFlowSubsystem")
        if cc then
            cc.ReportCircleFlow = nop
            cc.SendCircleData = nop
            cc.ReportPlayerPosition = nop
            cc.ReportCircleData = nop
        end
        if _G.ReportPlayerKillFlow then _G.ReportPlayerKillFlow = nop end
        if _G.ClientSecPlayerKillFlow then _G.ClientSecPlayerKillFlow = nop end
    end)

    -- 15. HAWK EYE / INSPECTION BLOCK
    pcall(function()
        local ClientHawk = package.loaded["GameLua.Mod.BaseMod.Client.Security.ClientHawkEyePatrolSubsystem"]
        if ClientHawk then
            for _, fn in ipairs({"_OnHawkSync","_OnHawkReportSuccess","_StartExitGameTimer",
                                 "_OnRecvInspectorBroadcastCount","SendReportTLog","ReportCheat"}) do
                if ClientHawk[fn] then ClientHawk[fn] = nop end
            end
            ClientHawk.CanInspectorBroadcast = retFalse
        end
        local InspectClient = package.loaded["GameLua.Mod.BaseMod.Client.Security.InspectionSystemReportClientLogicSubsystem"]
        if InspectClient then
            for _, fn in ipairs({"AskForInspector","ReportEnemy","KickOutOneTeam","OnReceiveInspectCmd",
                                 "ClientReportData","SendReportToInspector","SendKickOutOneTeam",
                                 "ClientNotifyInspectorImplementation","RecvNotifyInspector"}) do
                if InspectClient[fn] then InspectClient[fn] = nop end
            end
        end
        local InspectDS = package.loaded["GameLua.Mod.BaseMod.DS.Security.InspectionSystemReportDSLogicSubsystem"]
        if InspectDS then
            for _, fn in ipairs({"ServerKickOutOneTeamByPlayerImplementation","AddReportedCount",
                                 "AddInspectionRecord","BanPlayerByInspection","BroadCastToAllInspector",
                                 "ServerReportToInspectorImplementation","InitPlayerInspectionInfo"}) do
                if InspectDS[fn] then InspectDS[fn] = nop end
            end
        end
    end)

    print("[BYPASS] ✅ 15 Missing bypass modules auto-installed on file load")
end

-- ⚡ AUTO-RUN: File load hote hi turant chalega
pcall(InstallMissingBypasses)
-- ============================================================================

-- ↓↓↓ YEH PURANI LINES HAIN — INKO MAT CHHEDO ↓↓↓


-- =============================================================
-- SELECTIVE TRANSPLANT FROM 2.lua | ESP V2 + PREMIUM AIM ONLY
-- First-file auth, bypass, skins, speed, feedback and iPad unchanged.
-- =============================================================
local function InstallPremiumESP2AndAim()
    -- Import what donor's renderer expects in its original start-up scope.
    local GameplayData=require("GameLua.GameCore.Data.GameplayData")
    local EPawnState=import("EPawnState")
    _G.LexusConfig=_G.LexusConfig or {}
    _G.LexusState=_G.LexusState or {}
    _G.LexusState.CustomTextData=_G.LexusState.CustomTextData or {}
-- Persistent ESP feature settings.
local g_vipserver_ESPOptionDefaults = {
    Name=false, Line=false, Box=false, Health=false, Distance=false, Skeleton=false, Counter=false, GrenadeWarning=false, LootBox=false, ESPv2=false
}
_G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
for k,v in pairs(g_vipserver_ESPOptionDefaults) do
    if _G.g_vipserver_ESPOptions[k] == nil then _G.g_vipserver_ESPOptions[k] = v end
end
if type(_G.g_vipserver_ESPOptions.CounterOpacity) ~= "number" then _G.g_vipserver_ESPOptions.CounterOpacity = 100 end
if type(_G.g_vipserver_ESPOptions.CounterScale) ~= "number" then _G.g_vipserver_ESPOptions.CounterScale = 100 end
local g_vipserver_ESPSettingsFile = "VIP_SERVER_UMG_ESP_settings.lua"
local function g_vipserver_ESPSettingsPaths()
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        "Documents/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        "ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile,
        g_vipserver_ESPSettingsFile
    }
    local home=nil
    pcall(function() if os and os.getenv then home=os.getenv("HOME") end end)
    if type(home)=="string" and home~="" then
        table.insert(paths,1,home.."/Documents/ShadowTrackerExtra/Saved/SaveGames/"..g_vipserver_ESPSettingsFile)
    end
    return paths
end
-- Replace the SaveGames file only after write/flush/close succeed where Lua
-- exposes rename. A failed temporary write keeps the last saved file intact.
local function g_vipserver_ESPWriteSettings(path,payload)
    local atomic=os and type(os.rename)=="function"
    local target=atomic and path..".tmp" or path
    local opened,file=pcall(io.open,target,"w")
    if not opened or not file then return false,"Open failed: "..target end
    local closed=false
    local ok,err=pcall(function()
        local result,reason=file:write(payload)
        assert(result,reason or "Settings write failed")
        if file.flush then local flushed,why=file:flush();assert(flushed,why or "Settings flush failed") end
        local result,reason=file:close();closed=true
        assert(result,reason or "Settings close failed")
    end)
    if not closed then pcall(function() file:close() end) end
    if ok and atomic then
        local called,result,reason=pcall(os.rename,target,path)
        ok=called and result~=nil and result~=false
        err=ok and nil or (reason or result or "Settings rename failed")
    end
    if not ok and atomic and os.remove then pcall(os.remove,target) end
    return ok,err,atomic
end

local g_vipserver_ESPLoadedSettingsPath=nil

local function g_vipserver_ESPLoadSettings()
    if not io or type(io.open) ~= "function" then return false end
    local paths = g_vipserver_ESPSettingsPaths()
    local content=nil
    for _,path in ipairs(paths) do
        local ok,f=pcall(io.open,path,"r")
        if ok and f then
            local rok,text=pcall(function() return f:read("*a") end)
            pcall(function() f:close() end)
            if rok and type(text)=="string" and text~="" then content=text;g_vipserver_ESPLoadedSettingsPath=path;break end
        end
    end
    if not content then return false end
    for k in pairs(g_vipserver_ESPOptionDefaults) do
        local v=content:match(k.."%s*=%s*(true)") or content:match(k.."%s*=%s*(false)")
        if v then _G.g_vipserver_ESPOptions[k]=(v=="true") end
    end
    return true
end
g_vipserver_ESPLoadSettings()


-- ESP configuration made by VIP Server
_G.g_vipserver_VIPShotESP = _G.g_vipserver_VIPShotESP or {

    Enabled = true,
    MaxRangeMeters = 450.0,

    -- Target 60 updates/sec when the engine timer permits. No skeleton decimation.
    -- Discovery is separate from rendering; every rendered pose uses fresh projections.
    ScanInterval = 0.35,
    UpdateInterval = 1.0 / 60.0,
    WidgetBuildBudget = 96, -- New line widgets per update; existing widgets stay live.
    Profile = false,       -- Optional CPU timing in _G.g_vipserver_ESPDiagnostics.
    TransformInterval = 0.60,
    MaxRendered = 14,

    TracerThickness = 1.80,
    NameGap = 2.0,
    NameFontSize = 14,
    DistanceFontSize = 20,
    DistanceBelowFeet = 8.0,
}
if (tonumber(_G.g_vipserver_VIPShotESP.MaxRendered) or 0) < 1 then
    _G.g_vipserver_VIPShotESP.MaxRendered = 14
end
if (tonumber(_G.g_vipserver_VIPShotESP.MaxRangeMeters) or 0) < 400.0 then
    _G.g_vipserver_VIPShotESP.MaxRangeMeters = 450.0
end
-- Upgrade a table retained by an earlier hot-reload to the new readable marker size.
if (tonumber(_G.g_vipserver_VIPShotESP.DistanceFontSize) or 0) < 20 then
    _G.g_vipserver_VIPShotESP.DistanceFontSize = 20
end
-- Upgrade ESP intervals and widget build budget to eliminate micro-stutters.
if (_G.g_vipserver_VIPShotESP.PerformanceRevision or 0) < 2 then
    _G.g_vipserver_VIPShotESP.UpdateInterval = 0.038
    _G.g_vipserver_VIPShotESP.ScanInterval = 0.65
    _G.g_vipserver_VIPShotESP.TransformInterval = 1.2
    _G.g_vipserver_VIPShotESP.WidgetBuildBudget = 24
    _G.g_vipserver_VIPShotESP.PerformanceRevision = 2
end
_G.VIPShotESP = _G.g_vipserver_VIPShotESP

-- ESP runtime state made by VIP Server
local g_vipserver_ShotESP = {
    Canvas = nil,
    RootUI = nil,
    Enemies = {},
    Lines = {},
    Names = {},
    Boxes = {},
    HealthBars = {},
    Skeletons = {},
    Headers = {},
    Footers = {},
    BuildStage = {},
    BoneNameCache = {},
    Decorations = {},
    TemplateFont = nil,
    TemplateFontObject = nil,
    TemplateTypeface = nil,
    TemplateColorAndOpacity = nil,
    LastScanClock = -999.0,
    LastTransformClock = -999.0,
    LastWorld = nil,
    TracerOrigin = nil,

    CanvasScaleX = 1.0,
    CanvasScaleY = 1.0,
    CanvasOffsetX = 0.0,
    CanvasOffsetY = 0.0,
    ViewportW = nil,
    ViewportH = nil,
    RawViewportW = nil,
    RawViewportH = nil,
    HeaderRoots = {},
    Active = {},
    Alive = {},
    BoneMeshes = {},
    BonePoints = {},
    TimerClock = 0.0,
    Now = 0.0,
    Disabled = false,
    -- Bot detection result cache (avoids repeated IsAI calls every frame)
    _BotCache = {},
    RealCount = 0,
    BotCount = 0,
}

local V2 = _G.FVector2D
if not V2 then pcall(function() V2 = import("Vector2D") end) end
local V3 = _G.FVector
if not V3 then pcall(function() V3 = import("Vector") end) end
local LinearColor = _G.FLinearColor
if not LinearColor then pcall(function() LinearColor = import("LinearColor") end) end
local Anchors = _G.FAnchors
if not Anchors then pcall(function() Anchors = import("Anchors") or import("/Script/Slate.Anchors") end) end
local SlateBlueprintLibrary = nil
pcall(function() SlateBlueprintLibrary = import("SlateBlueprintLibrary") end)
local WidgetLayoutLibrary = nil
pcall(function() WidgetLayoutLibrary = import("WidgetLayoutLibrary") end)
local SlateColor = nil
pcall(function() SlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor") end)
local KismetTextLibrary = nil
pcall(function() KismetTextLibrary = import("KismetTextLibrary") or import("/Script/Engine.KismetTextLibrary") end)
local GameplayStaticsESP = nil
pcall(function() GameplayStaticsESP = import("GameplayStatics") end)
local ESPGameplayData=nil
pcall(function() ESPGameplayData=require("GameLua.GameCore.Data.GameplayData") end)

-- g_vipserver_ESPV2 made by VIP Server
local function g_vipserver_ESPV2(x, y)
    if V2 then return V2(x, y) end
    return {X = x, Y = y}
end

local function g_vipserver_ESPV3(x, y, z)
    if V3 then
        local ok, v = pcall(V3, x, y, z)
        if ok and v then return v end
    end
    return {X = x, Y = y, Z = z}
end

-- ESP color made by VIP Server
local function g_vipserver_ESPColor(r, g, b, a)
    if LinearColor then return LinearColor(r, g, b, a or 1.0) end
    return {R=r, G=g, B=b, A=a or 1.0}
end

-- ESP color theme made by VIP Server
local ESP_REAL = g_vipserver_ESPColor(0.42, 0.79, 1.00, 0.98)
local ESP_BOT  = g_vipserver_ESPColor(0.29, 0.87, 0.94, 0.98)
local ESP_WHITE = g_vipserver_ESPColor(1.0, 1.0, 1.0, 1.0)
local ESP_BLACK = g_vipserver_ESPColor(0.0, 0.0, 0.0, 1.0)
local ESP_TEXT_CLEAR = g_vipserver_ESPColor(0.0,0.0,0.0,0.0)
local ESP_HEADER_BG = g_vipserver_ESPColor(0.0, 0.0, 0.0, 0.78)

-- ESP gradient color made by VIP Server
local function g_vipserver_ESPScaleColor(color, factor, alphaMul)
    if not color then return g_vipserver_ESPColor(1, 1, 1, 1) end
    local r = math.max(0.0, math.min(1.0, (tonumber(color.R) or 1.0) * (factor or 1.0)))
    local g = math.max(0.0, math.min(1.0, (tonumber(color.G) or 1.0) * (factor or 1.0)))
    local b = math.max(0.0, math.min(1.0, (tonumber(color.B) or 1.0) * (factor or 1.0)))
    local a = math.max(0.0, math.min(1.0, (tonumber(color.A) or 1.0) * (alphaMul or 1.0)))
    return g_vipserver_ESPColor(r, g, b, a)
end

local ESP_REAL_DARK  = g_vipserver_ESPScaleColor(ESP_REAL, 0.68, 1.0)
local ESP_REAL_LIGHT = g_vipserver_ESPScaleColor(ESP_REAL, 1.12, 0.82)
local ESP_BOT_DARK   = g_vipserver_ESPScaleColor(ESP_BOT, 0.68, 1.0)
local ESP_BOT_LIGHT  = g_vipserver_ESPScaleColor(ESP_BOT, 1.10, 0.82)
local ESP_WHITE_SOFT = g_vipserver_ESPColor(0.94, 0.94, 0.94, 0.98)
local ESP_WHITE_GLOSS = g_vipserver_ESPColor(1.0, 1.0, 1.0, 0.34)

local g_vipserver_ESPTheme
do
local ESP_REAL_THEME = {Key="REAL",Main=ESP_REAL,Light=ESP_REAL_LIGHT,
    Text=g_vipserver_ESPColor(0.97,0.99,1.0,1.0),
    Background=g_vipserver_ESPColor(0.065,0.14,0.27,0.90),
    Empty=g_vipserver_ESPColor(0.075,0.17,0.30,0.88)}
local ESP_BOT_THEME = {Key="BOT",Main=ESP_BOT,Light=ESP_BOT_LIGHT,
    Text=g_vipserver_ESPColor(0.97,0.99,1.0,1.0),
    Background=g_vipserver_ESPColor(0.060,0.155,0.28,0.90),
    Empty=g_vipserver_ESPColor(0.070,0.19,0.31,0.88)}
local ESP_REAL_V2_THEME = {Key="REAL_V2",
    Main=g_vipserver_ESPColor(0.74,0.22,1.00,0.98),
    Light=g_vipserver_ESPColor(0.90,0.56,1.00,0.92),
    Text=g_vipserver_ESPColor(0.97,0.92,1.00,1.0),
    Background=g_vipserver_ESPColor(0.11,0.03,0.20,0.92),
    Empty=g_vipserver_ESPColor(0.16,0.05,0.28,0.90)}
local ESP_BOT_V2_THEME = {Key="BOT_V2",
    Main=g_vipserver_ESPColor(0.50,0.40,0.98,0.92),
    Light=g_vipserver_ESPColor(0.72,0.64,1.00,0.85),
    Text=g_vipserver_ESPColor(0.94,0.92,1.00,1.0),
    Background=g_vipserver_ESPColor(0.08,0.05,0.20,0.90),
    Empty=g_vipserver_ESPColor(0.12,0.09,0.26,0.88)}
g_vipserver_ESPTheme=function(isBot)
    if _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.ESPv2 == true then
        return isBot and ESP_BOT_V2_THEME or ESP_REAL_V2_THEME
    end
    return isBot and ESP_BOT_THEME or ESP_REAL_THEME
end
end
-- ESP object validation made by VIP Server
local function g_vipserver_ESPValid(obj)
    if not obj then return false end
    if not slua or not slua.isValid then return false end
    local ok, valid = pcall(slua.isValid, obj)
    return ok and valid == true
end

-- =============================================================================
-- Draws on the VIP Server ESP canvas and uses its real/bot scan counts.
-- Config: COUNTER_CONFIG.ini/.txt
--   W, H, FONT, OFFX, OFFY, TEXTY, LABEL1, LABEL2
-- =============================================================================
local CHE_IMAGE_URLS = {"https://files.catbox.moe/gggoq8.png"}
local CHE_W, CHE_H, CHE_FONT = 420.0, 105.0, 20
local CHE_OFFX, CHE_OFFY, CHE_TEXTY = 0.0, 0.0, 0.56
local CHE_LBL1, CHE_LBL2 = "ИГРОКИ", "БОТЫ"
local cheCfgCache = ""
local cheCfgPaths = {
    "/storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/COUNTER_CONFIG.ini",
    "/storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/COUNTER_CONFIG.ini",
    "/sdcard/Download/COUNTER_CONFIG.ini",
    "/sdcard/COUNTER/COUNTER_CONFIG.ini",
    "/storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/COUNTER_CONFIG.txt",
    "/storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/COUNTER_CONFIG.txt",
    "/sdcard/Download/COUNTER_CONFIG.txt",
    "/sdcard/COUNTER/COUNTER_CONFIG.txt",
}

local function cheLoadCfg()
    local f
    for _,p in ipairs(cheCfgPaths) do
        local ok, ff = pcall(io.open, p, "r")
        if ok and ff then f = ff break end
    end
    if not f then return end
    local data = f:read("*a")
    pcall(function() f:close() end)
    if not data or data == cheCfgCache then return end
    cheCfgCache = data
    local c = {}
    for line in (data.."\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("^%s+",""):gsub("%s+$","")
        if line ~= "" and line:sub(1,1) ~= "#" then
            local k, v = line:match("^([%w_]+)%s*=%s*(.-)%s*$")
            if k then c[k] = v end
        end
    end
    local n = tonumber(c.W)
    if n and n >= 60 and n <= 600 then CHE_W = n end
    n = tonumber(c.H)
    if n and n >= 30 and n <= 400 then CHE_H = n end
    n = tonumber(c.FONT)
    if n and n >= 6 and n <= 60 then CHE_FONT = math.max(8, math.floor(n * 0.75)) end
    n = tonumber(c.OFFX)
    if n and n >= -300 and n <= 300 then CHE_OFFX = n end
    n = tonumber(c.OFFY)
    if n and n >= -300 and n <= 300 then CHE_OFFY = n end
    n = tonumber(c.TEXTY)
    if n and n >= 0 and n <= 100 then CHE_TEXTY = n / 100 end
    if c.LABEL1 and c.LABEL1 ~= "" then CHE_LBL1 = c.LABEL1 end
    if c.LABEL2 and c.LABEL2 ~= "" then CHE_LBL2 = c.LABEL2 end
end

local cheTextureCache = {}

local function cheFileExists(path)
    if not path or path == "" then return false end
    local ok, f = pcall(io.open, path, "r")
    if ok and f then pcall(function() f:close() end) return true end
    return false
end

local function cheAssetPaths(name)
    return {
        "/storage/emulated/0/Android/data/com.tencent.ig/files/"..name,
        "/storage/emulated/0/Android/data/com.pubg.krmobile/files/"..name,
        "/storage/emulated/0/Android/data/com.vng.pubgmobile/files/"..name,
        "/storage/emulated/0/Android/data/com.rekoo.pubgm/files/"..name,
        "/storage/emulated/0/Android/data/com.tencent.tmgp.pubgmhd/files/"..name,
        name,
    }
end

local function cheSetBrush(widget, texture, tag, data)
    if not g_vipserver_ESPValid(widget) or not g_vipserver_ESPValid(texture) then return false end
    cheTextureCache[tag] = texture
    if data then
        if tag == "REAL" then data.Loaded = true end
        if tag == "BOT" then data.BotLoaded = true end
    end
    pcall(function()
        widget:SetBrushFromTexture(texture, false)
        widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
    end)
    return true
end

local function cheApplyTexture(widget, urls, tag, data)
    if not g_vipserver_ESPValid(widget) then return end
    local cached = cheTextureCache[tag]
    if g_vipserver_ESPValid(cached) then
        cheSetBrush(widget, cached, tag, data)
        return
    end
    for _,path in ipairs(cheAssetPaths("ic_danger_enemy.png")) do
        if cheFileExists(path) then
            local tex = nil
            pcall(function()
                local util = package.loaded["common.asset_util"] or require("common.asset_util")
                if util and util.GetAssetSync then tex = util.GetAssetSync(path) end
            end)
            if not g_vipserver_ESPValid(tex) then
                pcall(function()
                    if CGame and CGame.LoadObject then tex = CGame:LoadObject(path) end
                end)
            end
            if g_vipserver_ESPValid(tex) and cheSetBrush(widget, tex, tag, data) then return end
        end
    end
    local function tryDownload(i)
        if i > #urls then return end
        local url = urls[i]
        local done = false
        pcall(function()
            local task = import("AsyncTaskDownloadImage") or import("/Script/UMG.AsyncTaskDownloadImage")
            if task and task.DownloadImage then
                local op = task.DownloadImage(url)
                if op and op.OnSuccess then
                    op.OnSuccess:Add(function(tex)
                        if not done and g_vipserver_ESPValid(tex) then
                            done = true
                            cheSetBrush(widget, tex, tag, data)
                        end
                    end)
                end
                if op and op.OnFail then
                    op.OnFail:Add(function() if not done then tryDownload(i + 1) end end)
                end
            end
        end)
        if not done then
            pcall(function()
                local mm = _G.ModuleManager or package.loaded["GameLua.GameCore.Module.ModuleManager"]
                if not mm then pcall(function() mm = require("GameLua.GameCore.Module.ModuleManager") end) end
                local mgr = nil
                if mm and mm.GetModule and mm.CommonModuleConfig then
                    mgr = mm.GetModule(mm.CommonModuleConfig.image_download_mgr)
                end
                if not mgr then pcall(function() mgr = require("client.slua.logic.image_download.image_download_mgr") end) end
                if mgr and mgr.DownloadImageByHttpWrapper then
                    mgr:DownloadImageByHttpWrapper(url,
                        function(tex)
                            if not done and g_vipserver_ESPValid(tex) then
                                done = true
                                cheSetBrush(widget, tex, tag, data)
                            end
                        end,
                        function() if not done then tryDownload(i + 1) end end)
                end
            end)
        end
        if not done then
            pcall(function()
                local util = package.loaded["client.slua_ui_framework.util"]
                if not util then pcall(function() util = require("client.slua_ui_framework.util") end) end
                if util and util.SetTexture then
                    util.SetTexture(widget, url, {sync=false, onDownloadSuccess=function(tex)
                        if not done and g_vipserver_ESPValid(tex) then
                            done = true
                            cheSetBrush(widget, tex, tag, data)
                        end
                    end})
                end
            end)
        end
    end
    tryDownload(1)
end

local ChetanCounter = {
    bShowCounter = true,
    Data = {
        Img=nil, Slot=nil, TxtReal=nil, SlotReal=nil, TxtBot=nil, SlotBot=nil,
        LastReal=-1, LastBot=-1, Loaded=false, BotLoaded=false,
        LastRetry=0, bCreated=false, LastFont=nil,
        LastLbl1=nil, LastLbl2=nil, LastTextY=nil,
    },
}
_G.ChetanESP = ChetanCounter

local function cheAddText(canvas, label, x, y)
    local text = nil
    pcall(function() text = CGame:NewObjectFromPath("/Script/UMG.TextBlock", canvas) end)
    if not g_vipserver_ESPValid(text) then return nil, nil end
    local slot = nil
    pcall(function()
        text:SetText(label)
        if text.Font then
            local f = text.Font
            f.Size = CHE_FONT
            if f.OutlineSettings then
                f.OutlineSettings.OutlineSize = 3.0
                f.OutlineSettings.OutlineColor = g_vipserver_ESPColor(0,0,0,1)
            end
            text.Font = f
        end
        if text.SetFontSize then text:SetFontSize(CHE_FONT) end
        text:SetJustification(1)
        pcall(function() text:SetAutoWrapText(false) end)
        pcall(function()
            if SlateColor then
                text:SetColorAndOpacity(SlateColor(g_vipserver_ESPColor(1,1,1,1)))
            else
                text:SetColorAndOpacity(g_vipserver_ESPColor(1,1,1,1))
            end
        end)
        text:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        slot = canvas:AddChildToCanvas(text)
        if slot then
            slot:SetAutoSize(true)
            slot:SetAlignment(g_vipserver_ESPV2(0.5, 0.5))
            slot:SetPosition(g_vipserver_ESPV2(x, y))
            slot:SetZOrder(1010)
        end
    end)
    return text, slot
end

local function cheCreate(canvas, centerX, topY)
    local d = ChetanCounter.Data
    if g_vipserver_ESPValid(d.Img) then return true end
    local img = nil
    pcall(function() img = CGame:NewObjectFromPath("/Script/UMG.Image", canvas) end)
    if not g_vipserver_ESPValid(img) then return false end
    local slot = nil
    pcall(function()
        img:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        slot = canvas:AddChildToCanvas(img)
        if not slot then return end
        slot:SetAutoSize(false)
        slot:SetSize(g_vipserver_ESPV2(CHE_W, CHE_H))
        slot:SetPosition(g_vipserver_ESPV2(centerX - CHE_W * 0.5, topY))
        slot:SetZOrder(1005)
    end)
    if not slot then return false end
    local realText, realSlot = cheAddText(canvas, CHE_LBL1.." 0",
        centerX - CHE_W * 0.25, topY + CHE_H * CHE_TEXTY + 5.0)
    local botText, botSlot = cheAddText(canvas, CHE_LBL2.." 0",
        centerX + CHE_W * 0.17, topY + CHE_H * CHE_TEXTY + 5.0)
    if not realText or not botText then return false end
    d.Img, d.Slot = img, slot
    d.TxtReal, d.SlotReal = realText, realSlot
    d.TxtBot, d.SlotBot = botText, botSlot
    d.bCreated = true
    cheApplyTexture(img, CHE_IMAGE_URLS, "REAL", d)
    return true
end

function ChetanCounter.Hide()
    local d = ChetanCounter.Data
    local collapsed = UEnums.ESlateVisibility.Collapsed
    pcall(function()
        if g_vipserver_ESPValid(d.Img) then d.Img:SetWidgetVisibility(collapsed) end
        if g_vipserver_ESPValid(d.TxtReal) then d.TxtReal:SetWidgetVisibility(collapsed) end
        if g_vipserver_ESPValid(d.TxtBot) then d.TxtBot:SetWidgetVisibility(collapsed) end
    end)
end

function ChetanCounter.Purge()
    ChetanCounter.Hide()
    local d = ChetanCounter.Data
    pcall(function()
        if g_vipserver_ESPValid(d.Img) then d.Img:RemoveFromParent() end
        if g_vipserver_ESPValid(d.TxtReal) then d.TxtReal:RemoveFromParent() end
        if g_vipserver_ESPValid(d.TxtBot) then d.TxtBot:RemoveFromParent() end
    end)
    d.Img, d.Slot = nil, nil
    d.TxtReal, d.SlotReal = nil, nil
    d.TxtBot, d.SlotBot = nil, nil
    d.LastReal, d.LastBot = -1, -1
    d.Loaded, d.BotLoaded = false, false
    d.LastRetry, d.bCreated = 0, false
    d.LastFont, d.LastLbl1, d.LastLbl2, d.LastTextY = nil, nil, nil, nil
end

function ChetanCounter.Update(realCount, botCount, canvas, centerX, topY)
    cheLoadCfg()
    local d = ChetanCounter.Data
    if not ChetanCounter.bShowCounter then
        ChetanCounter.Hide()
        return
    end
    if not g_vipserver_ESPValid(canvas) then return end
    centerX = tonumber(centerX) or 0.0
    topY = tonumber(topY) or 36.0
    if not cheCreate(canvas, centerX, topY) then return end
    pcall(function()
        local opt = _G.g_vipserver_ESPOptions or {}
        local scalePct = math.max(40, math.min(150, tonumber(opt.CounterScale) or 100))
        local cScale = scalePct / 100.0
        local curW = CHE_W * cScale
        local curH = CHE_H * cScale
        local curFont = math.max(8, math.floor(CHE_FONT * cScale + 0.5))
        local alphaPct = math.max(0, math.min(100, tonumber(opt.CounterOpacity) or 100))
        local bgAlpha = alphaPct / 100.0
        local txtAlpha = math.max(0.35, bgAlpha)
        if d.Slot then
            d.Slot:SetSize(g_vipserver_ESPV2(curW, curH))
            d.Slot:SetPosition(g_vipserver_ESPV2(centerX - curW * 0.5 + CHE_OFFX, topY + CHE_OFFY))
        end
        if d.SlotReal then
            d.SlotReal:SetPosition(g_vipserver_ESPV2(centerX - curW * 0.25 + CHE_OFFX,
                topY + curH * CHE_TEXTY + 5.0 * cScale + CHE_OFFY))
        end
        if d.SlotBot then
            d.SlotBot:SetPosition(g_vipserver_ESPV2(centerX + curW * 0.17 + CHE_OFFX,
                topY + curH * CHE_TEXTY + 5.0 * cScale + CHE_OFFY))
        end
        if g_vipserver_ESPValid(d.Img) and d.LastBgAlpha ~= bgAlpha then
            pcall(function()
                if d.Img.SetRenderOpacity then d.Img:SetRenderOpacity(bgAlpha) end
                if d.Img.SetColorAndOpacity then d.Img:SetColorAndOpacity(g_vipserver_ESPColor(1,1,1,bgAlpha)) end
            end)
            d.LastBgAlpha = bgAlpha
        end
        if d.LastTxtAlpha ~= txtAlpha then
            for _,w in ipairs({d.TxtReal, d.TxtBot}) do
                if g_vipserver_ESPValid(w) and w.SetRenderOpacity then
                    pcall(function() w:SetRenderOpacity(txtAlpha) end)
                end
            end
            d.LastTxtAlpha = txtAlpha
        end
        local now = os.clock and os.clock() or 0
        if not d.Loaded and (now - d.LastRetry > 2.0) then
            d.LastRetry = now
            if g_vipserver_ESPValid(d.Img) then
                cheApplyTexture(d.Img, CHE_IMAGE_URLS, "REAL", d)
            end
        end
        if d.LastFont ~= curFont then
            for _,w in ipairs({d.TxtReal, d.TxtBot}) do
                if g_vipserver_ESPValid(w) then
                    pcall(function()
                        if w.Font then
                            local f = w.Font
                            f.Size = curFont
                            if f.OutlineSettings then
                                f.OutlineSettings.OutlineSize = math.max(1.0, 3.0 * cScale)
                                f.OutlineSettings.OutlineColor = g_vipserver_ESPColor(0,0,0,1)
                            end
                            w.Font = f
                        end
                        if w.SetFontSize then w:SetFontSize(curFont) end
                    end)
                end
            end
            d.LastFont = curFont
            d.LastReal, d.LastBot = -1, -1
        end
        if d.LastLbl1 ~= CHE_LBL1 or d.LastLbl2 ~= CHE_LBL2 or d.LastTextY ~= CHE_TEXTY then
            d.LastReal, d.LastBot = -1, -1
            d.LastLbl1, d.LastLbl2, d.LastTextY = CHE_LBL1, CHE_LBL2, CHE_TEXTY
        end
        if d.LastReal ~= realCount then
            if g_vipserver_ESPValid(d.TxtReal) then
                d.TxtReal:SetText(CHE_LBL1.." "..tostring(realCount or 0))
            end
            d.LastReal = realCount
        end
        if d.LastBot ~= botCount then
            if g_vipserver_ESPValid(d.TxtBot) then
                d.TxtBot:SetText(CHE_LBL2.." "..tostring(botCount or 0))
            end
            d.LastBot = botCount
        end
        local visible = UEnums.ESlateVisibility.HitTestInvisible
        if g_vipserver_ESPValid(d.Img) then d.Img:SetWidgetVisibility(visible) end
        if g_vipserver_ESPValid(d.TxtReal) then d.TxtReal:SetWidgetVisibility(visible) end
        if g_vipserver_ESPValid(d.TxtBot) then d.TxtBot:SetWidgetVisibility(visible) end
    end)
end

local ESPShared={}
function ESPShared.Finite(n)
    return type(n)=="number" and n==n and n>-math.huge and n<math.huge
end
function ESPShared.SafeNumber(value,fallback,lo,hi)
    local n=tonumber(value)
    if not ESPShared.Finite(n) then n=fallback end
    return math.max(lo,math.min(hi,n))
end
function ESPShared.VectorComponents(v) return tonumber(v.X),tonumber(v.Y),tonumber(v.Z) end
function ESPShared.VectorValues(v)
    if v==nil then return nil end
    local ok,x,y,z=pcall(ESPShared.VectorComponents,v)
    if ok and ESPShared.Finite(x) and ESPShared.Finite(y) and ESPShared.Finite(z)
        and math.abs(x)<1e12 and math.abs(y)<1e12 and math.abs(z)<1e12 then return x,y,z end
end

-- ESP timing made by VIP Server
local function g_vipserver_ESPNow()
    local t = nil
    pcall(function()
        local w = (slua and slua.getWorld and slua.getWorld()) or nil
        if GameplayStaticsESP and w and GameplayStaticsESP.GetRealTimeSeconds then
            t = GameplayStaticsESP.GetRealTimeSeconds(w)
        end
    end)
    t=tonumber(t)
    if ESPShared.Finite(t) and t>=0 then return t end
    -- os.clock measures CPU time on some platforms, not elapsed frame time.
    -- If the engine clock is unavailable, advance by executed timer delays.
    return ESPShared.SafeNumber(g_vipserver_ShotESP.TimerClock,0.0,0.0,1e12)
end

-- ESP world access made by VIP Server
local function g_vipserver_ESPWorld()
    local w = nil
    pcall(function() if slua and slua.getWorld then w = slua.getWorld() end end)
    return w
end

-- ESP player controller made by VIP Server
local function g_vipserver_ESPGetController()
    local pc = nil
    pcall(function()
        local GDP = ESPGameplayData
        if GDP and GDP.GetPlayerController then pc = GDP.GetPlayerController() end
    end)
    if not g_vipserver_ESPValid(pc) then
        pcall(function()
            if slua_GameFrontendHUD then pc = slua_GameFrontendHUD:GetPlayerController() end
        end)
    end
    return g_vipserver_ESPValid(pc) and pc or nil
end

-- ESP local player made by VIP Server
local function g_vipserver_ESPGetLocalCharacter()
    local c = nil
    pcall(function()
        local GDP = ESPGameplayData
        if GDP then
            if GDP.GetPlayerCharacter then c = GDP.GetPlayerCharacter() end
            if not g_vipserver_ESPValid(c) and GDP.GetLocalCharacter then c = GDP.GetLocalCharacter() end
        end
    end)
    if not g_vipserver_ESPValid(c) then
        local pc = g_vipserver_ESPGetController()
        pcall(function() if pc and pc.GetPawn then c = pc:GetPawn() end end)
    end
    return g_vipserver_ESPValid(c) and c or nil
end

-- g_vipserver_ESPGetPlayerState made by VIP Server
local function g_vipserver_ESPGetPlayerState(character)
    if not g_vipserver_ESPValid(character) then return nil end
    local ps = nil
    pcall(function()
        if character.GetPlayerStateSafety then ps = character:GetPlayerStateSafety() end
    end)
    if not g_vipserver_ESPValid(ps) then
        pcall(function() if character.GetPlayerState then ps = character:GetPlayerState() end end)
    end
    if not g_vipserver_ESPValid(ps) then
        pcall(function() ps = character.PlayerState end)
    end
    return g_vipserver_ESPValid(ps) and ps or nil
end

-- g_vipserver_ESPNormalizeName made by VIP Server
local function g_vipserver_ESPNormalizeName(value)
    if value == nil or value == false then return nil end
    local ok, text = pcall(tostring, value)
    if not ok or not text then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" or text == "nil" or text == "None" or text == "NULL" or text == "UNKNOWN" then return nil end
    if text:find("^userdata:") or text:find("^table:") then return nil end
    return text
end

-- ESP player name made by VIP Server
local function g_vipserver_ESPResolvePlayerName(character)
    if not g_vipserver_ESPValid(character) then return nil end
    local name = nil

-- take made by VIP Server
    local function take(value)
        if not name then name = g_vipserver_ESPNormalizeName(value) end
    end

    pcall(function() if character.GetPlayerNameSafety then take(character:GetPlayerNameSafety()) end end)
    pcall(function() if not name and character.GetPlayerName then take(character:GetPlayerName()) end end)
    pcall(function() if not name then take(character.PlayerName) end end)
    pcall(function() if not name then take(character.NickName) end end)
    pcall(function() if not name then take(character.AIPlayerName) end end)
    pcall(function() if not name then take(character.BotName) end end)

    if not name then
        local ps = g_vipserver_ESPGetPlayerState(character)
        if ps then
            pcall(function() if ps.GetPlayerName then take(ps:GetPlayerName()) end end)
            pcall(function() if not name then take(ps.PlayerName) end end)
            pcall(function() if not name then take(ps.PlayerNamePrivate) end end)
            pcall(function() if not name then take(ps.NickName) end end)
            pcall(function() if not name then take(ps.AccountName) end end)
            pcall(function() if not name then take(ps.AIPlayerName) end end)
        end
    end
    return name
end

-- g_vipserver_ESPGetPlayerKey made by VIP Server
local function g_vipserver_ESPGetPlayerKey(character)
    local key = nil
    pcall(function() if character.GetPlayerKey then key = character:GetPlayerKey() end end)
    if key == nil then pcall(function() key = character.PlayerKey end) end
    if key == nil then
        local ps = g_vipserver_ESPGetPlayerState(character)
        if ps then pcall(function() key = ps.PlayerKey end) end
    end
    if key == nil or tostring(key) == "" or tostring(key) == "0" or tostring(key) == "-1" then
        return tostring(character)
    end
    return tostring(key) .. "_" .. tostring(character)
end

-- ESP team detection made by VIP Server
local function g_vipserver_ESPGetTeamID(character)
    if not g_vipserver_ESPValid(character) then return nil end
    local id = nil
    pcall(function() if character.GetTeamID then id = character:GetTeamID() end end)
    if id == nil then pcall(function() id = character.TeamID end) end
    if id == nil then
        local ps = g_vipserver_ESPGetPlayerState(character)
        if ps then
            pcall(function() if ps.GetTeamID then id = ps:GetTeamID() end end)
            if id == nil then pcall(function() id = ps.TeamID end) end
        end
    end
    return id
end

-- ESP alive detection made by VIP Server
local ESPFinishedLastBreath,ESPDeadPawnState
pcall(function() ESPFinishedLastBreath=import("ECharacterHealthStatus").FinishedLastBreath end)
pcall(function() ESPDeadPawnState=EPawnState and EPawnState.Dead end)
local function ESPActorField(actor,key) return actor[key] end
local function ESPReadActorField(actor,key)
    local ok,value=pcall(ESPActorField,actor,key)
    if ok then return value end
end
local function ESPReadActorMethod(actor,key,...)
    local method=ESPReadActorField(actor,key)
    if type(method)=="function" then
        local ok,value=pcall(method,actor,...)
        if ok then return value end
    end
end
local function ESPActorDeadFlag(actor,key)
    local value=ESPReadActorField(actor,key)
    return value==true or value==1
end
local function g_vipserver_ESPIsAlive(character)
    if not g_vipserver_ESPValid(character) then return false,"invalid" end
    if ESPActorDeadFlag(character,"bDead") or ESPActorDeadFlag(character,"bIsDead")
        or ESPActorDeadFlag(character,"bIsDeadFlag") then return false,"dead" end
    if ESPFinishedLastBreath~=nil
        and ESPReadActorField(character,"HealthStatus")==ESPFinishedLastBreath then return false,"dead" end
    if ESPDeadPawnState~=nil then
        local state=ESPReadActorMethod(character,"HasPawnState",ESPDeadPawnState)
        if state==true or state==1 then return false,"dead" end
        state=ESPReadActorMethod(character,"HasState",ESPDeadPawnState)
        if state==true or state==1 then return false,"dead" end
    end
    local dead=ESPReadActorMethod(character,"IsDead")
    if dead==true or dead==1 then return false,"dead" end
    -- Knocked characters remain eligible even when their normal HP is zero.
    -- Terminal flags above always take precedence over the rescue state.
    local alive=ESPReadActorMethod(character,"IsAlive")
    if alive==true or alive==1 then return true,"alive" end
    local knocked=ESPReadActorMethod(character,"IsNearDeath")
    if knocked==true or knocked==1 then return true,"knocked" end
    if alive==false or alive==0 then return false,"dead" end
    local hp=ESPReadActorField(character,"Health")
    if not ESPShared.Finite(hp) then hp=ESPReadActorField(character,"HP") end
    if not ESPShared.Finite(hp) then hp=ESPReadActorMethod(character,"GetHealth") end
    if ESPShared.Finite(hp) then return hp>0,hp>0 and "alive" or "unknown" end
    -- Missing/failed replication is not positive evidence of life.
    return false,"unknown"
end

-- Event-driven V1/V2 visibility. The original shared life evaluator and Wall
-- renderer are deliberately untouched. 1=knocked, 2=confirmed dead, 3=exit pending.
ESPShared.Events={Records=setmetatable({}, {__mode="k"}),Clearers={}}
_G.LunarESPEvents=ESPShared.Events
do
    local E=ESPShared.Events
    function E.WorldChanged(world)
        if world==nil then return end
        if E.World~=nil and E.World~=world then
            if E.UnbindAll then E.UnbindAll() end
            E.Records=setmetatable({}, {__mode="k"})
        end
        E.World=world
    end

    local function eventActor(self)
        if not Client then return nil end
        -- Only queried on a native event, never by a new poll or timer. This
        -- prevents a first HUD update from discarding a new-world death event.
        E.WorldChanged(g_vipserver_ESPWorld())
        return self and self.Object
    end

    function E.Clear(actor)
        for _,clear in ipairs(E.Clearers) do pcall(clear,actor) end
    end

    function E.Spawn(self)
        local actor=eventActor(self)
        if actor~=nil then E.Records[actor]=nil end
    end

    function E.Death(self)
        local actor=eventActor(self)
        if actor==nil then return end
        if E.Records[actor]~=2 then
            E.Records[actor]=2
            E.Clear(actor)
        end
    end

    function E.NearDeath(self,isNearDeath)
        local actor=eventActor(self)
        if actor==nil or E.Records[actor]==2 then return end
        local status=ESPReadActorField(actor,"HealthStatus")
        if ESPFinishedLastBreath~=nil and status==ESPFinishedLastBreath then
            E.Records[actor]=2
            E.Clear(actor)
        elseif isNearDeath==true or isNearDeath==1 then
            if E.Records[actor]~=1 then
                E.Records[actor]=1
            end
        elseif isNearDeath==false or isNearDeath==0 then
            -- False can also accompany death. Do not equate it with rescue;
            -- require the original life result in the existing ESP pass too.
            if E.Records[actor]==1 then
                E.Records[actor]=3
                E.Clear(actor)
            end
        end
    end

    function E.Counted(actor)
        -- Preserve the original knocked-player behavior; only confirmed
        -- death adds an exclusion. Never change Frame.Entries[actor].Alive.
        return E.Records[actor]~=2
    end

    function E.IsKnocked(actor,snapshot)
        if not actor then return false end
        if E.Records[actor]==1 then return true end
        if snapshot and snapshot.LifeState=="knocked" then return true end
        local hs=ESPReadActorField(actor,"HealthStatus")
        if hs==1 then return true end
        local nd=ESPReadActorMethod(actor,"IsNearDeath")
        return nd==true or nd==1
    end

    function E.Visible(actor,snapshot)
        local state=E.Records[actor]
        if state==2 then return false end
        if state==3 then
            if not snapshot or not snapshot.Alive then return false end
            if snapshot.LifeState~="knocked" then
                E.Records[actor]=nil
            end
        end
        return snapshot and snapshot.Alive
    end

    function E.Project(pc,actor,state)
        local snapshot=ESPShared.GetFrameRecord(actor)
        if not E.Visible(actor,snapshot) then return nil,nil,false,"life" end
        local head,feet,onScreen,reason=ESPShared.ProjectActor(pc,actor,state)
        -- A native call can dispatch a lifecycle event during projection.
        if not E.Visible(actor,snapshot) then return nil,nil,false,"life" end
        return head,feet,onScreen,reason
    end

    function E.ClearIn(state,prune,actor)
        -- Reuse the existing pooled-widget cleanup. All keys except this
        -- actor's are kept, including actors beyond the display budget.
        for _,item in ipairs(state.Enemies) do
            if item.Character==actor then
                local key=item.Key
                local keep=setmetatable({[key]=false},{__index=function() return true end})
                state.Active[key]=nil
                state.Alive[key]=nil
                if state.LastProjected then state.LastProjected[key]=nil end
                prune(keep,keep)
            end
        end
    end

    -- Independent SLua multicast listeners. No CharacterBase method is changed.
    -- Add(function) returns an integer handle; Remove(handle) removes that
    -- listener only. See Tencent/sluaunreal LuaDelegate.cpp, LuaMultiDelegate.
    -- Insert this chunk inside the existing ESPShared.Events do/end block,
    -- replacing only the three BRPlayerCharacterBase handler overrides.
    local oldObserver=_G.__LunarESPEventObserver
    if oldObserver and oldObserver~=E and type(oldObserver.UnbindAll)=="function" then
        pcall(oldObserver.UnbindAll)
    end
    _G.__LunarESPEventObserver=E
    E.Bindings={}
    E.BindingCount=0
    E.BindingLimit=512
    E.ObserverDiagnostics={Bound=0,Unsupported=0,AddErrors=0,RemoveErrors=0}
    local observerGeneration=1
    local dispatchDepth=0
    local pendingAll=false
    local pendingActors={}

    local function observerMember(object,key)
        if object==nil then return nil end
        local ok,value=pcall(function() return object[key] end)
        if ok then return value end
    end
    local function observerValid(actor)
        if actor==nil then return false end
        if not slua or type(slua.isValid)~="function" then return false end
        local ok,yes=pcall(slua.isValid,actor)
        return ok and yes==true
    end
    local function removeBinding(actor,row)
        if E.Bindings[actor]~=row then return end
        E.Bindings[actor]=nil
        E.BindingCount=math.max(0,E.BindingCount-1)
        row.Active=false
        local tracked=_G.g_vipserver_TrackedCharacters
        local key=tostring(actor)
        if tracked and tracked[key]==actor then tracked[key]=nil end
        row.Actor[1]=nil
        for _,owned in ipairs(row.Handles) do
            local remove=observerMember(owned.Delegate,"Remove")
            if type(remove)=="function" then
                local ok=pcall(remove,owned.Delegate,owned.Handle)
                if not ok then E.ObserverDiagnostics.RemoveErrors=E.ObserverDiagnostics.RemoveErrors+1 end
            end
        end
        row.Handles={}
    end
    local function flushObserverCleanup()
        if dispatchDepth~=0 then return end
        if pendingAll then
            pendingAll=false
            for actor,row in pairs(E.Bindings) do removeBinding(actor,row) end
            pendingActors={}
        else
            for actor in pairs(pendingActors) do
                pendingActors[actor]=nil
                local row=E.Bindings[actor]
                if row then removeBinding(actor,row) end
            end
        end
    end
    function E.UnbindAll()
        -- Removing a Lua delegate during its native multicast dispatch is
        -- unsafe in SLua. Invalidate now; flush on the next existing ESP pass.
        observerGeneration=observerGeneration+1
        pendingAll=true
        for _,row in pairs(E.Bindings) do row.Active=false end
        flushObserverCleanup()
    end
    function E.Unobserve(actor)
        local row=E.Bindings[actor]
        if not row then return end
        row.Active=false
        if dispatchDepth~=0 then pendingActors[actor]=true
        else removeBinding(actor,row) end
    end
    local eventSpecs={
        {Name="IsEnterNearDeathDelegate",Handler="NearDeath"},
        {Name="OnDeathDelegate",Handler="Death"},
        {Name="OnPawnRespawnDelegate",Handler="Spawn"}
    }
    function E.Observe(actor)
        if not Client or actor==nil then return false end
        if pendingAll or next(pendingActors)~=nil then flushObserverCleanup() end
        local row=E.Bindings[actor]
        if row then return row.Bound end
        if not observerValid(actor) then return false end
        -- A hard bound limits listener retention even if enumeration fails.
        -- Unsupported actors still use the original live-state fallback.
        if E.BindingCount>=E.BindingLimit then return false end
        row={Active=true,Generation=observerGeneration,
            Actor=setmetatable({actor},{__mode="v"}),Handles={},Bound=false}
        E.Bindings[actor]=row
        E.BindingCount=E.BindingCount+1
        -- Native class lifecycle stays untouched. Existing pawn discovery
        -- supplies tracking/maintenance, and native respawn delegates clear ESP.
        _G.g_vipserver_TrackedCharacters=_G.g_vipserver_TrackedCharacters or {}
        _G.g_vipserver_TrackedCharacters[tostring(actor)]=actor
        if g_vipserver_StartSettingsMaintenance then
            pcall(g_vipserver_StartSettingsMaintenance,actor)
        end
        if not _G._BYPASS_DONE and type(_G._BYPASS_Execute)=="function" then
            pcall(_G._BYPASS_Execute)
        end
        for _,spec in ipairs(eventSpecs) do
            local delegate=observerMember(actor,spec.Name)
            local add=observerMember(delegate,"Add")
            local remove=observerMember(delegate,"Remove")
            if type(add)=="function" and type(remove)=="function" then
                local handler=spec.Handler
                local function observed(...)
                    local current=row.Actor[1]
                    if not row.Active or row.Generation~=observerGeneration
                        or _G.LunarESPEvents~=E or not observerValid(current) then return end
                    dispatchDepth=dispatchDepth+1
                    -- The existing state machine accepts self.Object. This
                    -- transient wrapper is never installed on a native class.
                    pcall(E[handler],{Object=current},...)
                    dispatchDepth=dispatchDepth-1
                    -- Cleanup is intentionally deferred until Observe/Sync.
                end
                local ok,handle=pcall(add,delegate,observed)
                if ok and type(handle)=="number" and handle>0 then
                    row.Handles[#row.Handles+1]={Delegate=delegate,Handle=handle}
                    row.Bound=true
                    E.ObserverDiagnostics.Bound=E.ObserverDiagnostics.Bound+1
                else
                    E.ObserverDiagnostics.AddErrors=E.ObserverDiagnostics.AddErrors+1
                end
            else
                E.ObserverDiagnostics.Unsupported=E.ObserverDiagnostics.Unsupported+1
            end
        end
        return row.Bound
    end
    function E.SyncObservedPawns(pawns)
        -- Called with the already-enumerated GetAllPlayerPawns result, never
        -- obtains a second actor list and never schedules another timer.
        flushObserverCleanup()
        for actor,row in pairs(E.Bindings) do
            -- Enumeration can temporarily omit a still-valid pawn. Keep its
            -- existing lifecycle listeners and death record so stale HP on
            -- return cannot resurrect ESP, and a real respawn while omitted
            -- can still release the record. Native invalidation/world reset
            -- removes these bounded listeners; no new poll or timer is added.
            if not observerValid(actor) then
                E.Unobserve(actor)
                E.Records[actor]=nil
            end
        end
        -- Native arrays are also observed by the existing GetFrameRecord
        -- pass. Even an unavailable/non-table list must release invalid rows.
        if type(pawns)~="table" then return end
        for _,actor in pairs(pawns) do
            if actor~=nil then E.Observe(actor) end
        end
    end

end

-- Bot cache uses the same actor/player key as pruning, with replication retries.
local function g_vipserver_ESPIsBot(character, key, providedCache, providedNow)
    if not g_vipserver_ESPValid(character) then return false end
    key = key or g_vipserver_ESPGetPlayerKey(character)
    local cache = providedCache or g_vipserver_ShotESP._BotCache
    local now = providedNow or g_vipserver_ShotESP.Now
    local entry = cache[key]
    if entry and now >= entry.Clock and now - entry.Clock < 2.0 then return entry.Value end
    local result = nil
    local function take(v)
        if result == nil and (v == true or v == false or v == 1 or v == 0) then
            result = (v == true or v == 1)
        end
    end
    pcall(function() if Game and Game.IsAI then take(Game:IsAI(character)) end end)
    if result == nil then pcall(function() take(character.bIsAI) end) end
    if result == nil then pcall(function() if character.IsBot then take(character:IsBot()) end end) end
    if result == nil then
        local ps = g_vipserver_ESPGetPlayerState(character)
        if ps then
            pcall(function() take(ps.bIsABot) end)
            pcall(function() take(ps.bIsBot) end)
            pcall(function() take(ps.bIsAI) end)
            if result == nil then pcall(function() if ps.IsBot then take(ps:IsBot()) end end) end
        end
    end
    -- Unresolved replication data is never cached as a permanent false.
    cache[key] = result ~= nil and {Value=result, Clock=now} or nil
    return result == true
end

-- ESP actor position made by VIP Server
local function g_vipserver_ESPActorLocation(character)
    local loc = nil
    if not g_vipserver_ESPValid(character) then return nil end
    pcall(function()
        if character.K2_GetActorLocation then loc = character:K2_GetActorLocation()
        elseif Game and Game.GetActorLocation then loc = Game:GetActorLocation(character) end
    end)
    return loc
end

-- ESP distance calculation made by VIP Server
local function g_vipserver_ESPDistanceMeters(a,b)
    local ax,ay,az=ESPShared.VectorValues(a)
    local bx,by,bz=ESPShared.VectorValues(b)
    if not ax or not bx then return math.huge end
    local dx,dy,dz=ax-bx,ay-by,az-bz
    return math.sqrt(dx*dx+dy*dy+dz*dz)/100.0
end


-- A memo lives for one scheduler callback only.
-- Callback-local values never retain actors, controllers or native locations
-- after Finish. The bounded pool keeps only reusable vector buffers.
ESPShared.Frame={Active=false,Entries={},Pool={},PoolLimit=256,Now=0,ViewAt=-999,Controllers={},Transforms={},TransformPool={}}
function ESPShared.Frame.Finish()
    local frame=ESPShared.Frame
    for actor,entry in pairs(frame.Entries) do
        frame.Entries[actor]=nil
        entry.Location=nil;entry.LocationX=nil;entry.LocationY=nil;entry.LocationZ=nil
        entry.DistanceOrigin=nil;entry.DistanceSquared=nil;entry.DistanceMeters=nil
        entry.Alive=false;entry.Projected=false;entry.OnScreen=false
        entry.HasHead=false;entry.HasFeet=false;entry.PC=nil
        if #frame.Pool<frame.PoolLimit then frame.Pool[#frame.Pool+1]=entry end
    end
    for pc in pairs(frame.Controllers) do frame.Controllers[pc]=nil end
    for state,value in pairs(frame.Transforms) do
        frame.Transforms[state]=nil
        if #frame.TransformPool<4 then frame.TransformPool[#frame.TransformPool+1]=value end
    end
    frame.DistanceOrigin=nil;frame.OriginX=nil;frame.OriginY=nil;frame.OriginZ=nil
    frame.Pawns=nil;frame.Active=false;frame.V1CanvasChecked=false
end
function ESPShared.Frame.Begin(now)
    ESPShared.Frame.Finish()
    ESPShared.Frame.Now=now;ESPShared.Frame.Active=true
end
function ESPShared.GetFrameRecord(actor)
    local frame=ESPShared.Frame
    local entry=frame.Active and frame.Entries[actor]
    if entry then return entry end
    if ESPShared.Events.Observe then ESPShared.Events.Observe(actor) end
    entry=frame.Active and table.remove(frame.Pool) or nil
    if not entry then entry={} end
    entry.Alive,entry.LifeState=g_vipserver_ESPIsAlive(actor)
    entry.Projected=false;entry.OnScreen=false;entry.HasHead=false;entry.HasFeet=false
    entry.Location=entry.Alive and g_vipserver_ESPActorLocation(actor) or nil
    entry.LocationX,entry.LocationY,entry.LocationZ=ESPShared.VectorValues(entry.Location)
    if not entry.LocationX then entry.Location=nil end
    if frame.Active and actor~=nil then frame.Entries[actor]=entry end
    return entry
end
function ESPShared.GetFramePawns()
    if ESPShared.Frame.Active and ESPShared.Frame.Pawns then return ESPShared.Frame.Pawns end
    local pawns
    pcall(function() if Game and Game.GetAllPlayerPawns then pawns=Game:GetAllPlayerPawns() end end)
    -- The native CharacterBase already maintains this public registry.
    -- Read it only when the engine pawn getter is unavailable; no native
    -- AddCharacter/RemoveCharacter or lifecycle method is replaced.
    if not pawns and GameplayData then
        if type(GameplayData.GetAllPlayerCharacters)=="function" then
            pcall(function()pawns=GameplayData.GetAllPlayerCharacters()end)
        end
        if not pawns and type(GameplayData.GetAllCharacters)=="function" then
            pcall(function()pawns=GameplayData.GetAllCharacters()end)
        end
    end
    if ESPShared.Frame.Active then ESPShared.Frame.Pawns=pawns end
    local E=ESPShared.Events
    local now=ESPShared.Frame.Active and ESPShared.Frame.Now or g_vipserver_ESPNow()
    if E.SyncObservedPawns and (not E.SyncDue or now>=E.SyncDue or now<(E.SyncClock or now)) then
        E.SyncObservedPawns(pawns);E.SyncDue=now+1;E.SyncClock=now
    end
    return pawns
end
function ESPShared.DistanceSquaredFrom(entry,origin)
    if not entry or not entry.LocationX then return math.huge end
    local frame=ESPShared.Frame
    if frame.Active and entry.DistanceOrigin==origin and entry.DistanceSquared~=nil then return entry.DistanceSquared end
    local x,y,z
    if frame.Active and frame.DistanceOrigin==origin then
        x,y,z=frame.OriginX,frame.OriginY,frame.OriginZ
    else
        x,y,z=ESPShared.VectorValues(origin)
        if frame.Active then frame.DistanceOrigin=origin;frame.OriginX=x;frame.OriginY=y;frame.OriginZ=z end
    end
    if not x then
        if frame.Active then entry.DistanceOrigin=origin;entry.DistanceSquared=math.huge;entry.DistanceMeters=nil end
        return math.huge
    end
    local dx,dy,dz=x-entry.LocationX,y-entry.LocationY,z-entry.LocationZ
    local squared=dx*dx+dy*dy+dz*dz
    if frame.Active then entry.DistanceOrigin=origin;entry.DistanceSquared=squared;entry.DistanceMeters=nil end
    return squared
end
function ESPShared.DistanceMetersFrom(entry,origin)
    local squared=ESPShared.DistanceSquaredFrom(entry,origin)
    if ESPShared.Frame.Active and entry.DistanceMeters~=nil then return entry.DistanceMeters end
    local distance=math.sqrt(squared)/100.0
    if ESPShared.Frame.Active then entry.DistanceMeters=distance end
    return distance
end
function ESPShared.InRange(entry,origin,maxRange)
    if not ESPShared.Finite(maxRange) or maxRange<=0 then return ESPShared.DistanceMetersFrom(entry,origin)<=maxRange end
    local squared=ESPShared.DistanceSquaredFrom(entry,origin)
    if squared==math.huge then return false end
    local limit=maxRange*100.0;limit=limit*limit
    -- Preserve the original sqrt/division decision at floating-point boundaries.
    if math.abs(squared-limit)<=math.max(1,limit)*1e-12 then
        return ESPShared.DistanceMetersFrom(entry,origin)<=maxRange
    end
    return squared<limit
end
function ESPShared.ProjectionControllerValid(pc)
    if pc==nil then return false end
    local frame=ESPShared.Frame
    if frame.Active then
        local cached=frame.Controllers[pc]
        if cached~=nil then return cached end
        local valid=g_vipserver_ESPValid(pc);frame.Controllers[pc]=valid;return valid
    end
    return g_vipserver_ESPValid(pc)
end
function ESPShared.CanvasTransform(state)
    local frame=ESPShared.Frame
    local value=frame.Active and frame.Transforms[state]
    local rx,ry,rox,roy=state.CanvasScaleX,state.CanvasScaleY,state.CanvasOffsetX,state.CanvasOffsetY
    if not value or value.RX~=rx or value.RY~=ry or value.ROX~=rox or value.ROY~=roy then
        value=value or (frame.Active and table.remove(frame.TransformPool)) or {}
        value.RX=rx;value.RY=ry;value.ROX=rox;value.ROY=roy
        value.SX=ESPShared.SafeNumber(rx,1,0.00001,100)
        value.SY=ESPShared.SafeNumber(ry,1,0.00001,100)
        value.OX=ESPShared.SafeNumber(rox,0,-1e7,1e7)
        value.OY=ESPShared.SafeNumber(roy,0,-1e7,1e7)
        if frame.Active then frame.Transforms[state]=value end
    end
    return value.SX,value.SY,value.OX,value.OY
end
function ESPShared.AssignProbeVector(vector,x,y,z)
    vector.X=x;vector.Y=y;vector.Z=z
end
function ESPShared.UpdateProbeVector(vector,x,y,z)
    if vector and pcall(ESPShared.AssignProbeVector,vector,x,y,z) then return vector end
    return g_vipserver_ESPV3(x,y,z)
end

-- Validate all cached candidates before display caps. Reuse the list and alive
-- map, so dead/out-of-range actors are pruned on the next scheduled HUD update.
local function g_vipserver_ESPFilterEnemies(list, myLocation, maxRange, alive, hideBots)
    for key in pairs(alive) do alive[key]=nil end
    local count,kept,realCount,botCount=#list,0,0,0
    maxRange=tonumber(maxRange) or 450.0
    if maxRange~=maxRange or maxRange<=0 or maxRange==math.huge then maxRange=450.0 end
    for i=1,count do
        local item=list[i]
        local character=item and item.Character
        local snapshot=item and item.Key and ESPShared.GetFrameRecord(character)
        if snapshot and snapshot.Alive and ESPShared.Events.Counted(character) and not (hideBots and item.IsBot) then
            local location=snapshot.Location
            local distance=ESPShared.DistanceMetersFrom(snapshot,myLocation)
            if distance<=maxRange then
                item.Distance=distance
                kept=kept+1;list[kept]=item;alive[item.Key]=true
                if item.IsBot then botCount=botCount+1 else realCount=realCount+1 end
            end
        end
    end
    for i=kept+1,count do list[i]=nil end
    return realCount,botCount
end

-- ESP character vertical bounds made by VIP Server
local function g_vipserver_ESPGetCharacterVerticalBounds(character,cachedLocation)
    if not g_vipserver_ESPValid(character) then return nil, nil end

    local center, halfHeight = nil, nil
    local capsule = nil

    pcall(function()
        if character.GetCapsuleComponent then
            capsule = character:GetCapsuleComponent()
        elseif character.CapsuleComponent then
            capsule = character.CapsuleComponent
        end
    end)

    if capsule and g_vipserver_ESPValid(capsule) then
        pcall(function()
            if capsule.K2_GetComponentLocation then
                center = capsule:K2_GetComponentLocation()
            elseif capsule.GetComponentLocation then
                center = capsule:GetComponentLocation()
            end

            if capsule.GetScaledCapsuleHalfHeight then
                halfHeight = capsule:GetScaledCapsuleHalfHeight()
            elseif capsule.GetUnscaledCapsuleHalfHeight then
                halfHeight = capsule:GetUnscaledCapsuleHalfHeight()
            elseif capsule.CapsuleHalfHeight then
                halfHeight = capsule.CapsuleHalfHeight
            end
        end)
    end

    local cx,cy,cz=ESPShared.VectorValues(center)
    if center and not cx then center=nil end
    if not center then center=cachedLocation end
    if not center then
        pcall(function()
            if character.K2_GetActorLocation then
                center = character:K2_GetActorLocation()
            end
        end)
    end

    if not center then
        pcall(function()
            if Game and Game.GetActorLocation then
                center = Game:GetActorLocation(character)
            end
        end)
    end

    if not cx then cx,cy,cz=ESPShared.VectorValues(center) end
    if not cx then return nil,nil end

    halfHeight=tonumber(halfHeight)
    if not ESPShared.Finite(halfHeight) or halfHeight<10 or halfHeight>200 then
        halfHeight = 85
        pcall(function()
            if character.bIsCrouched then halfHeight = 60 end
            if character.IsProne and character:IsProne() then halfHeight = 25 end
        end)
    end

    return center, halfHeight, cx, cy, cz
end

-- ESP head and feet position made by VIP Server
local function g_vipserver_ESPGetCharacterBoxLocs(character,cachedLocation)
    local center, halfHeight, x, y, z = g_vipserver_ESPGetCharacterVerticalBounds(character,cachedLocation)
    if not x or not halfHeight then return nil,nil end

    local headLoc = g_vipserver_ESPV3(
        x,
        y,
        z + halfHeight
    )

    local feetLoc = g_vipserver_ESPV3(
        x,
        y,
        z - halfHeight
    )

    return headLoc, feetLoc, center
end

-- ESP head position made by VIP Server

-- ESP feet position made by VIP Server

-- Bounded inactive HUD widgets. Records retain native widget/slot structure,
-- never an enemy key, actor, name, delegate, bone mesh or controller. Collapsed
-- widgets stay under the same canvas so reuse does not allocate CanvasSlots.
local ESPWidgetPool={}
do
local shapes={
    Line={Fields={"Widget","Slot","PosVec","SizeVec","VectorReuseDisabled"},Check={"Widget","Slot"},Limit=256},
    NameV2={Fields={"Widget","Text","DistanceText","TextSlot","DistanceSlot","Slot"},
        Check={"Widget","Text","DistanceText","TextSlot","DistanceSlot","Slot"},Limit=16},
    NameV1={Fields={"Widget","BottomLine","HealthBg","HealthFill","Text","DistanceText",
        "LineSlot","HealthBgSlot","HealthFillSlot","TextSlot","DistanceSlot","Slot"},
        Check={"Widget","BottomLine","HealthBg","HealthFill","Text","DistanceText",
        "LineSlot","HealthBgSlot","HealthFillSlot","TextSlot","DistanceSlot","Slot"},Limit=16},
    Decor={Fields={"Widget","Slot","Groups"},Check={"Widget","Slot"},Limit=8},
    Header={Fields={"Widget","Slot","Groups"},Check={"Widget","Slot"},Limit=8},
}
local function remove(widget,pool)
    if pool and pool.Remove then pool.Remove(widget)
    elseif widget then pcall(function() widget:RemoveFromParent() end) end
end
local function weight(data)
    local count=1
    if data.Groups then
        for _,group in pairs(data.Groups) do count=count+#group end
    elseif data.Text then count=data.BottomLine and 6 or 3 end
    return count
end
local function resetGroups(groups)
    if not groups then return end
    for _,group in pairs(groups) do
        for field in pairs(group) do if type(field)~="number" then group[field]=nil end end
        for _,piece in ipairs(group) do
            local w,s,pv,sv,disabled=piece.Widget,piece.Slot,piece.PosVec,piece.SizeVec,piece.VectorReuseDisabled
            for field in pairs(piece) do piece[field]=nil end
            piece.Widget,piece.Slot,piece.PosVec,piece.SizeVec,piece.VectorReuseDisabled=w,s,pv,sv,disabled
            piece.Visible=false
        end
    end
end
function ESPWidgetPool.New(capacity)
    return {Bins={},Canvas=nil,Enabled=true,Weight=0,Capacity=capacity,
        Reused=0,Released=0,Created=0,Discarded=0}
end
ESPWidgetPool.V2=ESPWidgetPool.New(1024)
ESPWidgetPool.V1=ESPWidgetPool.New(128)
function ESPWidgetPool.Flush(pool)
    for kind,bin in pairs(pool.Bins) do
        for i=#bin,1,-1 do
            local item=bin[i];bin[i]=nil;remove(item.Widget,pool)
            for key in pairs(item) do item[key]=nil end
        end
        pool.Bins[kind]=nil
    end
    pool.Canvas=nil;pool.Weight=0
end
function ESPWidgetPool.Tag(pool,kind,canvas,data)
    if pool.Canvas~=canvas then ESPWidgetPool.Flush(pool);pool.Canvas=canvas end
    data.PoolOwner=pool;data.PoolKind=kind;data.PoolCanvas=canvas
    pool.Created=pool.Created+1
    return data
end
function ESPWidgetPool.Release(data)
    if data.PoolReleased then return true end
    local pool,kind,canvas=data.PoolOwner,data.PoolKind,data.PoolCanvas
    if not pool or not pool.Enabled or pool.Canvas~=canvas or data.Broken
        or not g_vipserver_ESPValid(data.Widget) then return false end
    local shape=shapes[kind]
    if not shape then return false end
    local bin=pool.Bins[kind]
    if not bin then bin={};pool.Bins[kind]=bin end
    local cost=weight(data)
    if #bin>=shape.Limit or pool.Weight+cost>pool.Capacity then return false end
    local ok=pcall(function()
        data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        if data.Text then data.Text:SetText("") end
        if data.DistanceText then data.DistanceText:SetText("") end
        if data.Groups then
            for _,group in pairs(data.Groups) do
                for _,piece in ipairs(group) do
                    if piece.Broken then error("POOL_BROKEN_PIECE") end
                    if piece.Visible~=false then
                        piece.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                    end
                end
            end
        end
    end)
    if not ok then return false end
    resetGroups(data.Groups)
    local item={Weight=cost}
    for _,field in ipairs(shape.Fields) do item[field]=data[field] end
    -- Clear even caller-added fields so a reference never follows another enemy.
    for field in pairs(data) do data[field]=nil end
    data.PoolReleased=true
    bin[#bin+1]=item;pool.Weight=pool.Weight+cost;pool.Released=pool.Released+1
    return true
end
function ESPWidgetPool.Take(pool,kind,canvas)
    if pool.Canvas~=canvas then ESPWidgetPool.Flush(pool);pool.Canvas=canvas end
    if not pool.Enabled then return nil end
    local shape,bin=shapes[kind],pool.Bins[kind]
    if not shape or not bin then return nil end
    while #bin>0 do
        local item=bin[#bin];bin[#bin]=nil;pool.Weight=pool.Weight-item.Weight
        local valid=true
        for _,field in ipairs(shape.Check) do
            if not g_vipserver_ESPValid(item[field]) then valid=false;break end
        end
        if valid and item.Groups then
            for _,group in pairs(item.Groups) do
                for _,piece in ipairs(group) do
                    if not g_vipserver_ESPValid(piece.Widget) or not g_vipserver_ESPValid(piece.Slot) then
                        valid=false;break
                    end
                end
                if not valid then break end
            end
        end
        -- Missing bindings or externally detached/reparented widgets fall back
        -- to normal construction, rather than assuming their CanvasSlot works.
        if valid then
            local ok,parent=pcall(function() return item.Widget:GetParent() end)
            valid=ok and parent==canvas
        end
        if valid then
            local data={PoolOwner=pool,PoolKind=kind,PoolCanvas=canvas}
            for _,field in ipairs(shape.Fields) do data[field]=item[field] end
            resetGroups(data.Groups)
            pool.Reused=pool.Reused+1
            return data
        end
        remove(item.Widget,pool);pool.Discarded=pool.Discarded+1
        for key in pairs(item) do item[key]=nil end
    end
    return nil
end
end

-- ESP widget destroy made by VIP Server
local function g_vipserver_ESPDestroyWidgetData(data)
    if not data then return end
    if ESPWidgetPool.Release(data) then return end
    for _, field in ipairs({"Widget", "Container", "Text", "DistanceText"}) do
        local widget=data[field]
        if g_vipserver_ESPValid(widget) then
            pcall(function() widget:RemoveFromParent() end)
        end
    end
end

-- ESP widget cleanup made by VIP Server
local function g_vipserver_ESPResetWidgets()
    ESPWidgetPool.V2.Enabled=false
    for _, data in pairs(g_vipserver_ShotESP.Lines) do g_vipserver_ESPDestroyWidgetData(data) end
    for _, data in pairs(g_vipserver_ShotESP.Names) do g_vipserver_ESPDestroyWidgetData(data) end
    for _, group in pairs(g_vipserver_ShotESP.Boxes) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    for _, group in pairs(g_vipserver_ShotESP.HealthBars) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    for _, group in pairs(g_vipserver_ShotESP.Skeletons) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    for _, group in pairs(g_vipserver_ShotESP.Headers) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    for _, group in pairs(g_vipserver_ShotESP.Footers) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    g_vipserver_ShotESP.Lines = {}
    g_vipserver_ShotESP.Names = {}
    g_vipserver_ShotESP.Boxes = {}
    g_vipserver_ShotESP.HealthBars = {}
    g_vipserver_ShotESP.Skeletons = {}
    for _, data in pairs(g_vipserver_ShotESP.HeaderRoots) do g_vipserver_ESPDestroyWidgetData(data) end
    g_vipserver_ShotESP.HeaderRoots = {}
    g_vipserver_ShotESP.Headers = {}
    g_vipserver_ShotESP.Footers = {}
    g_vipserver_ShotESP.BuildStage = {}
    g_vipserver_ShotESP.BoneNameCache = {}
    for _,data in pairs(g_vipserver_ShotESP.Decorations) do g_vipserver_ESPDestroyWidgetData(data) end
    g_vipserver_ShotESP.Decorations = {}
    if ChetanCounter and ChetanCounter.Purge then ChetanCounter.Purge() end
    pcall(GrenadeResetWidgets)
    if g_vipserver_ShotESP.ResetLootBox then pcall(g_vipserver_ShotESP.ResetLootBox) end
    g_vipserver_ShotESP.Canvas = nil
    g_vipserver_ShotESP.RootUI = nil
    g_vipserver_ShotESP.Enemies = {}
    g_vipserver_ShotESP.Active = {}
    g_vipserver_ShotESP.Alive = {}
    g_vipserver_ShotESP.BoneMeshes = {}
    g_vipserver_ShotESP.BonePoints = {}
    g_vipserver_ShotESP.TemplateFont = nil
    g_vipserver_ShotESP.TemplateFontObject = nil
    g_vipserver_ShotESP.TemplateTypeface = nil
    g_vipserver_ShotESP.TemplateColorAndOpacity = nil
    g_vipserver_ShotESP.ViewportW, g_vipserver_ShotESP.ViewportH = nil, nil
    g_vipserver_ShotESP.RawViewportW, g_vipserver_ShotESP.RawViewportH = nil, nil
    g_vipserver_ShotESP.TracerOrigin = nil
    g_vipserver_ShotESP.LastScanClock = -999.0
    g_vipserver_ShotESP.LastTransformClock = -999.0
    g_vipserver_ShotESP.LastController = nil
    g_vipserver_ShotESP.LastPawn = nil
    g_vipserver_ShotESP._BotCache = {}
    g_vipserver_ShotESP.RealCount = 0
    g_vipserver_ShotESP.BotCount = 0
    ESPWidgetPool.Flush(ESPWidgetPool.V2)
    ESPWidgetPool.V2.Enabled=true
end

-- ESP HUD canvas made by VIP Server
local function g_vipserver_ESPGetCanvas()
    if g_vipserver_ESPValid(g_vipserver_ShotESP.Canvas) then return g_vipserver_ShotESP.Canvas end
    local root = nil
    pcall(function()
        local InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        if InGameUITools and InGameUITools.GetMainControlBaseUI then root = InGameUITools.GetMainControlBaseUI() end
    end)
    if not g_vipserver_ESPValid(root) then return nil end
    g_vipserver_ShotESP.RootUI = root
    local canvas = nil
    pcall(function()
        if g_vipserver_ESPValid(root.CanvasPanel_0) then canvas = root.CanvasPanel_0
        elseif g_vipserver_ESPValid(root.CanvasPanel_42) then canvas = root.CanvasPanel_42 end
    end)
    if g_vipserver_ESPValid(canvas) then g_vipserver_ShotESP.Canvas = canvas return canvas end
    return nil
end

-- Discover a valid FontObject from existing HUD TextBlocks so dynamic TextBlocks always render glyphs
local function g_vipserver_ESPGetTemplateTextStyle()
    if g_vipserver_ESPValid(g_vipserver_ShotESP.TemplateFontObject) then
        return g_vipserver_ShotESP.TemplateFont
    end

    local visited = 0
    local function scanWidget(w, depth)
        if not w or depth > 6 or visited > 250 then return false end
        if not g_vipserver_ESPValid(w) then return false end
        visited = visited + 1

        local found = false
        pcall(function()
            if w.SetText and w.SetFont and w.Font then
                local f = w.Font
                if f and g_vipserver_ESPValid(f.FontObject) then
                    g_vipserver_ShotESP.TemplateFont = f
                    g_vipserver_ShotESP.TemplateFontObject = f.FontObject
                    pcall(function() g_vipserver_ShotESP.TemplateTypeface = f.TypefaceFontName end)
                    pcall(function() g_vipserver_ShotESP.TemplateColorAndOpacity = w.ColorAndOpacity end)
                    found = true
                end
            end
        end)
        if found then return true end

        local childCount = 0
        pcall(function() if w.GetChildrenCount then childCount = tonumber(w:GetChildrenCount()) or 0 end end)
        for i = 0, childCount - 1 do
            local child = nil
            pcall(function() child = w:GetChildAt(i) end)
            if child and scanWidget(child, depth + 1) then return true end
        end

        local treeRoot = nil
        pcall(function() if w.WidgetTree and w.WidgetTree.RootWidget then treeRoot = w.WidgetTree.RootWidget end end)
        if treeRoot and treeRoot ~= w and scanWidget(treeRoot, depth + 1) then return true end

        return false
    end

    local canvas = g_vipserver_ESPGetCanvas()
    if canvas then scanWidget(canvas, 0) end
    if not g_vipserver_ESPValid(g_vipserver_ShotESP.TemplateFontObject) and g_vipserver_ESPValid(g_vipserver_ShotESP.RootUI) then
        scanWidget(g_vipserver_ShotESP.RootUI, 0)
    end

    if not g_vipserver_ESPValid(g_vipserver_ShotESP.TemplateFontObject) and slua and slua.loadObject then
        for _, path in ipairs({
            "/Engine/EngineFonts/Roboto.Roboto",
            "/Engine/EngineFonts/Roboto",
            "/Engine/EngineFonts/DroidSansFallback.DroidSansFallback"
        }) do
            local ok, obj = pcall(slua.loadObject, path)
            if ok and g_vipserver_ESPValid(obj) then
                g_vipserver_ShotESP.TemplateFontObject = obj
                break
            end
        end
    end

    return g_vipserver_ShotESP.TemplateFont
end

-- ESP viewport size made by VIP Server
local function g_vipserver_ESPViewport(pc)
    local w,h
    local function take(x,y)
        x,y=tonumber(x),tonumber(y)
        if ESPShared.Finite(x) and ESPShared.Finite(y) and x>200 and y>200 and x<1e6 and y<1e6 then w,h=x,y;return true end
    end
    pcall(function()
        if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportSize then
            local v=WidgetLayoutLibrary.GetViewportSize(pc);if v then take(v.X,v.Y) end
        end
    end)
    if not w then pcall(function() local x,y=pc:GetViewportSize();take(x,y) end) end
    if not w then pcall(function() local v=g_vipserver_ESPV2(0,0);pc:GetViewportSize(v);take(v.X,v.Y) end) end
    if not w then pcall(function() local x,y=pc:GetViewportSize(0,0);take(x,y) end) end
    return w or 2400.0,h or 1080.0
end

-- ESP HUD canvas made by VIP Server
local function g_vipserver_ESPGetCanvasLocalSize()
    local canvas = g_vipserver_ESPGetCanvas()
    if not g_vipserver_ESPValid(canvas) then return nil, nil end

    local cw, ch = nil, nil
    pcall(function()
        local geo = canvas:GetCachedGeometry()
        if not geo then return end

        local size = nil
        if geo.GetLocalSize then
            size = geo:GetLocalSize()
        elseif SlateBlueprintLibrary and SlateBlueprintLibrary.GetLocalSize then
            size = SlateBlueprintLibrary.GetLocalSize(geo)
        end

        if size and ESPShared.Finite(size.X) and ESPShared.Finite(size.Y) and size.X > 100 and size.Y > 100 then
            cw, ch = tonumber(size.X), tonumber(size.Y)
        end
    end)

    return cw, ch
end

-- ESP canvas transform made by VIP Server
local function g_vipserver_ESPUpdateCanvasTransform(pc)
    local canvas = g_vipserver_ESPGetCanvas()
    if not g_vipserver_ESPValid(canvas) then return false end

    local calibrated = false

    pcall(function()
        if SlateBlueprintLibrary and SlateBlueprintLibrary.AbsoluteToLocal then
            local geo = canvas:GetCachedGeometry()
            if geo then
                local p0 = SlateBlueprintLibrary.AbsoluteToLocal(
                    geo,
                    g_vipserver_ESPV2(0, 0)
                )
                local p1 = SlateBlueprintLibrary.AbsoluteToLocal(
                    geo,
                    g_vipserver_ESPV2(100, 100)
                )

                if p0 and p1
                    and ESPShared.Finite(p0.X) and ESPShared.Finite(p0.Y)
                    and ESPShared.Finite(p1.X) and ESPShared.Finite(p1.Y)
                    and math.abs(p0.X)<1e7 and math.abs(p0.Y)<1e7
                    and p1.X>p0.X and p1.Y>p0.Y
                    and p1.X-p0.X<10000 and p1.Y-p0.Y<10000 then

                    g_vipserver_ShotESP.CanvasScaleX = (p1.X - p0.X) / 100.0
                    g_vipserver_ShotESP.CanvasScaleY = (p1.Y - p0.Y) / 100.0
                    g_vipserver_ShotESP.CanvasOffsetX = p0.X
                    g_vipserver_ShotESP.CanvasOffsetY = p0.Y
                    calibrated = true
                end
            end
        end
    end)

    if not calibrated then
        local scale = 1.0
        pcall(function()
            if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportScale then
                local s = WidgetLayoutLibrary.GetViewportScale(pc)
                if ESPShared.Finite(s) and s>=0.01 and s<=100 then
                    scale = s
                end
            end
        end)

        g_vipserver_ShotESP.CanvasScaleX = 1.0 / scale
        g_vipserver_ShotESP.CanvasScaleY = 1.0 / scale
        g_vipserver_ShotESP.CanvasOffsetX = 0.0
        g_vipserver_ShotESP.CanvasOffsetY = 0.0
    end

    return true
end

-- ESP world to HUD projection made by VIP Server
local function g_vipserver_ESPProject(pc,worldLoc)
    local frame=ESPShared.Frame
    -- Skeleton results own their output; only the immediate raw scratch is shared.
    if not frame.RawPixel then frame.RawPixel=g_vipserver_ESPV2(0,0) end
    local pix=ESPShared.ProjectRaw(pc,worldLoc,frame.Active and frame.RawPixel or nil)
    if not pix then return nil end
    local sx,sy,ox,oy=ESPShared.CanvasTransform(g_vipserver_ShotESP)
    return g_vipserver_ESPV2(pix.X*sx+ox,pix.Y*sy+oy)
end

-- Fresh projections deliberately avoid screen-space lerp: it adds camera lag
-- and desynchronizes the capsule outline from the independently projected bones.

local function g_vipserver_ESPActorOnScreen(head,feet,minX,minY,maxX,maxY)
    local function usable(p)
        return p and ESPShared.Finite(p.X) and ESPShared.Finite(p.Y)
    end
    head=usable(head) and head or nil;feet=usable(feet) and feet or nil
    if not head and not feet then return false end
    head=head or feet;feet=feet or head
    return math.max(head.X,feet.X)>=minX and math.min(head.X,feet.X)<=maxX
        and math.max(head.Y,feet.Y)>=minY and math.min(head.Y,feet.Y)<=maxY
end

function ESPShared.ViewSize(pc)
    local now=ESPShared.Frame.Active and ESPShared.Frame.Now or g_vipserver_ESPNow()
    if not ESPShared.Frame.Active or ESPShared.Frame.ViewPC~=pc or now<ESPShared.Frame.ViewAt or now-ESPShared.Frame.ViewAt>=0.25 then
        ESPShared.Frame.ViewW,ESPShared.Frame.ViewH=g_vipserver_ESPViewport(pc)
        ESPShared.Frame.ViewPC=pc;ESPShared.Frame.ViewAt=now
    end
    return ESPShared.Frame.ViewW,ESPShared.Frame.ViewH
end
function ESPShared.NativeProject(pc,location,pix)
    return pc:ProjectWorldLocationToScreen(location,pix,true)
end
function ESPShared.ActorProbeLocations(actor,entry)
    local center,height,x,y,z=g_vipserver_ESPGetCharacterVerticalBounds(actor,entry.Location)
    if not x or not height then return nil,nil end
    entry.WorldHead=ESPShared.UpdateProbeVector(entry.WorldHead,x,y,z+height)
    entry.WorldFeet=ESPShared.UpdateProbeVector(entry.WorldFeet,x,y,z-height)
    return entry.WorldHead,entry.WorldFeet
end
function ESPShared.ProjectRaw(pc,location,pix)
    if not ESPShared.VectorValues(location) or not ESPShared.ProjectionControllerValid(pc) then return nil end
    pix=pix or g_vipserver_ESPV2(0,0);pix.X=0;pix.Y=0
    local ok,result,out=pcall(ESPShared.NativeProject,pc,location,pix)
    if out then pix=out end
    local good,x,y=pcall(function() return tonumber(pix.X),tonumber(pix.Y) end)
    if not ok or not good or not ESPShared.Finite(x) or not ESPShared.Finite(y) or math.abs(x)>=1e7 or math.abs(y)>=1e7 then return nil,"unavailable" end
    if result==false or result==0 then return nil,"offscreen" end
    if result~=true and result~=1 and not (result==nil and (x~=0 or y~=0)) then return nil,"unavailable" end
    return pix,"visible"
end
function ESPShared.ProbeActor(pc,actor)
    local entry=ESPShared.GetFrameRecord(actor)
    if entry.Projected and entry.PC==pc then return entry end
    entry.Projected=true;entry.PC=pc;entry.OnScreen=false;entry.ProjectionReason="unavailable"
    if not entry.Alive or not entry.Location then return entry end
    local ok,head,feet=pcall(ESPShared.ActorProbeLocations,actor,entry)
    if not ok then return entry end
    entry.RawHead=entry.RawHead or g_vipserver_ESPV2(0,0)
    entry.RawFeet=entry.RawFeet or g_vipserver_ESPV2(0,0)
    local hp,hr=ESPShared.ProjectRaw(pc,head,entry.RawHead)
    local fp,fr=ESPShared.ProjectRaw(pc,feet,entry.RawFeet)
    if hp then entry.RawHead=hp end;if fp then entry.RawFeet=fp end
    entry.HasHead=hp~=nil;entry.HasFeet=fp~=nil
    local width,height=ESPShared.ViewSize(pc)
    entry.OnScreen=g_vipserver_ESPActorOnScreen(hp,fp,0,0,width,height)
    if entry.OnScreen then entry.ProjectionReason="visible"
    elseif hp or fp or hr=="offscreen" or fr=="offscreen" then entry.ProjectionReason="offscreen" end
    return entry
end
function ESPShared.CanvasBounds(pc,state)
    local width,height=ESPShared.ViewSize(pc)
    local sx,sy,ox,oy=ESPShared.CanvasTransform(state)
    local maxX,maxY=ox+width*sx,oy+height*sy
    if ESPShared.Finite(state.ViewportW) and state.ViewportW>1 then maxX=math.min(maxX,ox+state.ViewportW) end
    if ESPShared.Finite(state.ViewportH) and state.ViewportH>1 then maxY=math.min(maxY,oy+state.ViewportH) end
    return ox,oy,maxX,maxY
end
function ESPShared.ProjectActor(pc,actor,state)
    local entry=ESPShared.ProbeActor(pc,actor)
    if not entry.OnScreen then return nil,nil,false,entry.ProjectionReason end
    local sx,sy,ox,oy=ESPShared.CanvasTransform(state)
    local prefix=state==g_vipserver_ShotESP and "V2" or "V1"
    local function convert(raw,field)
        local p=entry[field] or g_vipserver_ESPV2(0,0);entry[field]=p
        p.X=raw.X*sx+ox;p.Y=raw.Y*sy+oy;return p
    end
    local head=entry.HasHead and convert(entry.RawHead,prefix.."Head") or nil
    local feet=entry.HasFeet and convert(entry.RawFeet,prefix.."Feet") or nil
    local minX,minY,maxX,maxY=ESPShared.CanvasBounds(pc,state)
    local visible=g_vipserver_ESPActorOnScreen(head,feet,minX,minY,maxX,maxY)
    return head,feet,visible,visible and "visible" or "offscreen"
end


-- ESP text setter with FText conversion fallback

-- ESP font style made by VIP Server
local function g_vipserver_ESPSetFont(textWidget, size)
    if not g_vipserver_ESPValid(textWidget) then return end
    g_vipserver_ESPGetTemplateTextStyle()
    pcall(function()
        local f = textWidget.Font or g_vipserver_ShotESP.TemplateFont
        if f then
            if g_vipserver_ESPValid(g_vipserver_ShotESP.TemplateFontObject) then
                pcall(function() f.FontObject = g_vipserver_ShotESP.TemplateFontObject end)
            end
            if g_vipserver_ShotESP.TemplateTypeface then
                pcall(function() f.TypefaceFontName = g_vipserver_ShotESP.TemplateTypeface end)
            end
            pcall(function() f.Size = size end)
            if f.OutlineSettings then
                pcall(function()
                    local os = f.OutlineSettings
                    os.OutlineSize = 0
                    os.OutlineColor = ESP_TEXT_CLEAR
                    f.OutlineSettings = os
                end)
            end
            pcall(function() textWidget:SetFont(f) end)
            pcall(function() textWidget.Font = f end)
        end
        if textWidget.SetShadowOffset then
            pcall(function() textWidget:SetShadowOffset(g_vipserver_ESPV2(0.0,0.0)) end)
        end
        if textWidget.SetShadowColorAndOpacity then
            pcall(function() textWidget:SetShadowColorAndOpacity(ESP_TEXT_CLEAR) end)
        end
    end)
end

-- ESP text color made by VIP Server
local function g_vipserver_ESPSetTextColor(textWidget, color)
    if not g_vipserver_ESPValid(textWidget) or not color then return end
    local applied = false
    pcall(function()
        local sc = textWidget.ColorAndOpacity or g_vipserver_ShotESP.TemplateColorAndOpacity or (SlateColor and SlateColor())
        if sc then
            sc.SpecifiedColor = color
            pcall(function() sc.ColorUseRule = 0 end)
            local check = sc.SpecifiedColor
            if check and tonumber(check.A) and tonumber(check.A) > 0 then
                textWidget:SetColorAndOpacity(sc)
                pcall(function() textWidget.ColorAndOpacity = sc end)
                applied = true
            end
        end
    end)
    if not applied then
        pcall(function() textWidget:SetColorAndOpacity(color) end)
    end
    pcall(function() if textWidget.SetOpacity then textWidget:SetOpacity(1.0) end end)
    pcall(function() if textWidget.SetRenderOpacity then textWidget:SetRenderOpacity(1.0) end end)
end

-- ESP line widget made by VIP Server
local function g_vipserver_ESPCreateLine(color,parent)
    local canvas = parent or g_vipserver_ESPGetCanvas()
    if not g_vipserver_ESPValid(canvas) then return nil end
    local budget = g_vipserver_ShotESP.BuildRemaining
    if budget ~= nil then
        if budget <= 0 then return nil end
        g_vipserver_ShotESP.BuildRemaining = budget - 1
    end
    local pooled=canvas==g_vipserver_ShotESP.Canvas and ESPWidgetPool.Take(ESPWidgetPool.V2,"Line",canvas)
    if pooled then
        local ok=pcall(function() pooled.Widget:SetBrushColor(color) end)
        if ok then pooled.Visible=false;return pooled end
        pcall(function() pooled.Widget:RemoveFromParent() end)
    end
    local border = nil
    pcall(function() border = CGame:NewObjectFromPath("/Script/UMG.Border", canvas) end)
    if not g_vipserver_ESPValid(border) then return nil end
    pcall(function()
        border:SetBrushColor(color)
        border:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        border:SetRenderTransformPivot(g_vipserver_ESPV2(0.0, 0.5))
    end)
    local slot = nil
    pcall(function() slot = canvas:AddChildToCanvas(border) end)
    if not slot then g_vipserver_ESPDestroyWidgetData({Widget=border}) return nil end
    pcall(function() slot:SetAutoSize(false) slot:SetZOrder(30) end)
    local data={Widget=border, Slot=slot}
    if canvas==g_vipserver_ShotESP.Canvas then ESPWidgetPool.Tag(ESPWidgetPool.V2,"Line",canvas,data) end
    return data
end

local function _aye_set_vis(widget, vis)
    widget:SetWidgetVisibility(vis)
end

local function _aye_apply_line_reused(data, x1, y1, len, thickness, angle)
    local posVec = data.PosVec
    if not posVec then
        posVec = g_vipserver_ESPV2(x1, y1 - thickness * 0.5)
        data.PosVec = posVec
    else
        posVec.X = x1
        posVec.Y = y1 - thickness * 0.5
    end
    local sizeVec = data.SizeVec
    if not sizeVec then
        sizeVec = g_vipserver_ESPV2(len, thickness)
        data.SizeVec = sizeVec
    else
        sizeVec.X = len
        sizeVec.Y = thickness
    end
    data.Slot:SetPosition(posVec)
    data.Slot:SetSize(sizeVec)
    data.Widget:SetRenderAngle(angle)
    if not data.Visible then
        data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
    end
end

local function _aye_apply_line_alloc(data, x1, y1, len, thickness, angle)
    data.Slot:SetPosition(g_vipserver_ESPV2(x1, y1 - thickness * 0.5))
    data.Slot:SetSize(g_vipserver_ESPV2(len, thickness))
    data.Widget:SetRenderAngle(angle)
    if not data.Visible then
        data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
    end
end

-- ESP line made by VIP Server (zero-closure hot path)
local _atan2 = math.atan2 or math.atan
local _rad2deg = 180.0 / math.pi
local function g_vipserver_ESPDrawLine(data, x1, y1, x2, y2, thickness)
    if not data or not data.Widget or not data.Slot then return false end
    local dx, dy = x2 - x1, y2 - y1
    local lenSq = dx * dx + dy * dy
    if lenSq < 1.0 then
        if data.Visible ~= false then
            pcall(_aye_set_vis, data.Widget, UEnums.ESlateVisibility.Collapsed)
            data.Visible = false
        end
        return false
    end
    local unchanged = data.Visible == true and data.X1 and
        math.abs(data.X1 - x1) < 0.50 and math.abs(data.Y1 - y1) < 0.50 and
        math.abs(data.X2 - x2) < 0.50 and math.abs(data.Y2 - y2) < 0.50 and
        math.abs((data.Thickness or 0) - thickness) < 0.05
    if unchanged then return true end
    local len = math.sqrt(lenSq)
    local angle = _atan2(dy, dx) * _rad2deg
    local setterOK
    if data.VectorReuseDisabled then
        setterOK = pcall(_aye_apply_line_alloc, data, x1, y1, len, thickness, angle)
    else
        setterOK = pcall(_aye_apply_line_reused, data, x1, y1, len, thickness, angle)
        if not setterOK then
            data.VectorReuseDisabled = true
            data.PosVec = nil
            data.SizeVec = nil
            setterOK = pcall(_aye_apply_line_alloc, data, x1, y1, len, thickness, angle)
        end
    end
    if not setterOK then data.Broken = true return false end
    data.Broken = false
    data.X1, data.Y1, data.X2, data.Y2, data.Thickness = x1, y1, x2, y2, thickness
    data.Visible = true
    return true
end

-- ESP widget hide made by VIP Server (zero-closure)
local function g_vipserver_ESPHide(data)
    if data and data.Visible ~= false and data.Widget then
        local ok = pcall(_aye_set_vis, data.Widget, UEnums.ESlateVisibility.Collapsed)
        if not ok then data.Broken = true end
        data.Visible = false
    end
end

local function g_vipserver_ESPDestroyGroup(group)
    if not group then return end
    for _, data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end
end

-- Check native widget validity at discovery cadence; failed setters mark a
-- piece broken immediately. This avoids an IsValid bridge call per piece/frame.
local function g_vipserver_ESPGroupHealthy(group)
    if not group then return false end
    local now = g_vipserver_ShotESP.Now
    local validate = not group.ValidatedAt or now < group.ValidatedAt or now-group.ValidatedAt >= 0.35
    for _, data in ipairs(group) do
        if data.Broken or (validate and not g_vipserver_ESPValid(data.Widget)) then return false end
    end
    if validate then group.ValidatedAt = now end
    return true
end

-- Keep partial groups across ticks; budgeted creation prevents first-visibility spikes.
local function g_vipserver_ESPLineGroup(registry, key, count, color, parent)
    local group = registry[key]
    if group and not g_vipserver_ESPGroupHealthy(group) then
        g_vipserver_ESPDestroyGroup(group)
        group = nil
    end
    if not group or #group > count then
        g_vipserver_ESPDestroyGroup(group)
        group = {}
        registry[key] = group
    end
    while #group < count do
        local data = g_vipserver_ESPCreateLine(color, parent)
        if not data then return nil end
        group[#group + 1] = data
        g_vipserver_ESPHide(data)
    end
    return group
end

-- Existing geometry and widgets are reused. Stable identity performs no native
-- color setters; failed brush assignments remain eligible for retry.
local function g_vipserver_ESPApplyGroupTheme(group,theme,kind)
    if not group or group.ThemeKey==theme.Key then return end
    local ok=pcall(function()
        for i,piece in ipairs(group) do
            local color=theme.Main
            if kind=="Header" then
                if i>=23 then color=theme.Background
                elseif i>=9 and i<=12 then color=theme.Light end
            elseif kind=="Arcs" then
                if i>=11 and i<=20 then color=theme.Light end
            elseif kind=="Footer" then
                if i<=4 then color=theme.Light end
            elseif kind=="Health" then
                if i==1 then color=theme.Background
                elseif i>=10 then color=theme.Light
                else color=theme.Empty end
            end
            piece.Widget:SetBrushColor(color)
        end
    end)
    if ok then group.ThemeKey=theme.Key end
end

local function g_vipserver_ESPHideGroup(group)
    if not group then return end
    for _, data in ipairs(group) do g_vipserver_ESPHide(data) end
end

local function g_vipserver_ESPHideDetailedEnemy(key)
    g_vipserver_ESPHide(g_vipserver_ShotESP.Lines[key])
    g_vipserver_ESPHideGroup(g_vipserver_ShotESP.Boxes[key])
    g_vipserver_ESPHideGroup(g_vipserver_ShotESP.HealthBars[key])
    g_vipserver_ESPHideGroup(g_vipserver_ShotESP.Skeletons[key])
    g_vipserver_ESPHideGroup(g_vipserver_ShotESP.Headers[key])
    local decor=g_vipserver_ShotESP.Decorations[key]
    if decor and decor.Visible~=false then pcall(function() decor.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) decor.Visible=false end
end

local g_vipserver_ESPHealthRatio

local function g_vipserver_ESPSetGroupVisible(group,visible)
    if not group or group.GroupVisible==visible then return end
    for _,data in ipairs(group) do
        if visible then
            pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible) end)
            data.Visible=true
        else g_vipserver_ESPHide(data) end
    end
    group.GroupVisible=visible
end

local function g_vipserver_ESPCreateDecorationRoot(poolKind)
    local canvas=g_vipserver_ESPGetCanvas()
    if not g_vipserver_ESPValid(canvas) then return nil end
    poolKind=poolKind or "Decor"
    local pooled=ESPWidgetPool.Take(ESPWidgetPool.V2,poolKind,canvas)
    if pooled then
        local ok=pcall(function()
            pooled.Slot:SetZOrder(poolKind=="Header" and 30 or 29)
            pooled.Widget:SetRenderScale(g_vipserver_ESPV2(1.0,1.0))
            pooled.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        end)
        if ok then pooled.Visible=true;return pooled end
        pcall(function() pooled.Widget:RemoveFromParent() end)
    end
    local root=nil
    pcall(function() root=CGame:NewObjectFromPath("/Script/UMG.CanvasPanel",canvas) end)
    if not g_vipserver_ESPValid(root) then return nil end
    local slot=nil
    pcall(function() slot=canvas:AddChildToCanvas(root) end)
    if not slot then g_vipserver_ESPDestroyWidgetData({Widget=root}) return nil end
    pcall(function()
        slot:SetAutoSize(false)
        slot:SetSize(g_vipserver_ESPV2(1000.0,1400.0))
        slot:SetZOrder(29)
        root:SetRenderTransformPivot(g_vipserver_ESPV2(0.0,0.0))
        root:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
    end)
    return ESPWidgetPool.Tag(ESPWidgetPool.V2,poolKind,canvas,{Widget=root,Slot=slot,Groups={},Visible=true})
end

local function g_vipserver_ESPDecorGroup(data,name,count,color)
    return g_vipserver_ESPLineGroup(data.Groups,name,count,color,data.Widget)
end


local function g_vipserver_ESPBuildArcs(data)
    local group=g_vipserver_ESPDecorGroup(data,"Arcs",26,ESP_REAL)
    if not group then return nil end
    if group.Built then return group end
    local cx,cy,half,ry=500.0,385.0,268.0,180.0
    -- Progressive stroke curve: 2x at both corners, 5x at the center.
    -- Red base thickness is 3.0; white base thickness is 1.5.
    local redThickness={6.0,10.5,15.0,10.5,6.0}
    local whiteThickness={3.0,5.25,7.5,5.25,3.0}
    local index=1
    for _,side in ipairs({-1,1}) do
        local previous=nil
        for step=0,5 do
            local angle=(-70+step*28)*math.pi/180
            local p={X=cx+side*half*math.cos(angle),Y=cy+ry*math.sin(angle)}
            if previous then
                g_vipserver_ESPDrawLine(group[index],previous.X,previous.Y,p.X,p.Y,redThickness[step])
                index=index+1
            end
            previous=p
        end
    end
    local tickIndex=21
    for _,side in ipairs({-1,1}) do
        local x=cx+side*half*1.02
        for _,oy in ipairs({-24.0,0.0,24.0}) do
            g_vipserver_ESPDrawLine(group[tickIndex],x-side*5.0,cy+oy,x+side*2.0,cy+oy,2.2)
            tickIndex=tickIndex+1
        end
    end
    local ih,ir=half*.82,ry*.76
    for _,side in ipairs({-1,1}) do
        local previous=nil
        for step=0,5 do
            local angle=(-54+step*(108/5))*math.pi/180
            local p={X=cx+side*ih*math.cos(angle),Y=cy+ir*math.sin(angle)}
            if previous then
                pcall(function() group[index].Widget:SetBrushColor(ESP_WHITE) end)
                g_vipserver_ESPDrawLine(group[index],previous.X,previous.Y,p.X,p.Y,whiteThickness[step])
                index=index+1
            end
            previous=p
        end
    end
    group.Built=true group.GroupVisible=true
    return group
end

local function g_vipserver_ESPBuildHealth(data)
    local group=g_vipserver_ESPDecorGroup(data,"Health",11,ESP_REAL)
    if not group then return nil end
    if group.Built then return group end
    -- Twice the original footprint so distant health remains readable.
    local x,barBottom,barTop,barW=700.0,1120.0,564.0,60.0
    pcall(function()
        for i=1,11 do group[i].Widget:SetBrushColor(ESP_REAL) end
    end)
    g_vipserver_ESPDrawLine(group[1],x,barTop,x,barBottom,barW)
    local sh=(barBottom-barTop)/8
    for i=1,8 do
        local y1=barBottom-(i-1)*sh-2
        local y2=barBottom-i*sh+2
        g_vipserver_ESPDrawLine(group[i+1],x,y1,x,y2,barW*.64)
    end
    g_vipserver_ESPDrawLine(group[10],x-barW*.5,barTop,x+barW*.5,barTop,2.0)
    g_vipserver_ESPDrawLine(group[11],x-barW*.5,barBottom,x+barW*.5,barBottom,2.0)
    group.Built=true group.GroupVisible=true group.Filled=-1
    return group
end

local function g_vipserver_ESPBuildFooter(data)
    local group=g_vipserver_ESPDecorGroup(data,"Footer",6,ESP_WHITE)
    if not group then return nil end
    if group.Built then return group end
    local cx,y,w=500.0,1243.0,394.0
    local s={{cx-w*.5,y,cx-w*.29,y},{cx-w*.5,y,cx-w*.58,y-7},{cx+w*.29,y,cx+w*.5,y},{cx+w*.5,y,cx+w*.58,y-7},{cx-w*.23,y,cx-w*.19,y},{cx+w*.19,y,cx+w*.23,y}}
    for i,v in ipairs(s) do pcall(function() group[i].Widget:SetBrushColor(i>=5 and ESP_REAL or ESP_WHITE) end) g_vipserver_ESPDrawLine(group[i],v[1],v[2],v[3],v[4],i>=5 and 2.2 or 1.6) end
    group.Built=true group.GroupVisible=true
    return group
end

local function g_vipserver_ESPUpdateDecoration(key,character,head,feet,opt,stage,isBot)
    local enabled=opt.Name or opt.Box or opt.Health or opt.Distance
    local data=g_vipserver_ShotESP.Decorations[key]
    if not enabled or not head or not feet then
        if data and data.Visible~=false then pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) data.Visible=false end
        return
    end
    if not data or not g_vipserver_ESPValid(data.Widget) then
        g_vipserver_ESPDestroyWidgetData(data)
        data=g_vipserver_ESPCreateDecorationRoot()
        g_vipserver_ShotESP.Decorations[key]=data
    end
    if not data then return end
    local h=math.abs(feet.Y-head.Y)
    if h<8 then return end
    local scale=h/1000.0
    local x,y=head.X-500.0*scale,head.Y-200.0*scale
    local moved=not data.X or math.abs(data.X-x)>=.25 or math.abs(data.Y-y)>=.25
    local scaled=not data.Scale or math.abs(data.Scale-scale)>=.001
    if moved then
        local ok=pcall(function() data.Slot:SetPosition(g_vipserver_ESPV2(x,y)) end)
        if ok then data.X,data.Y=x,y end
    end
    if scaled then
        local ok=pcall(function() data.Widget:SetRenderScale(g_vipserver_ESPV2(scale,scale)) end)
        if ok then data.Scale=scale else data.Scale=nil end
    end
    if data.Visible~=true then
        local ok=pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible) end)
        if ok then data.Visible=true end
    end
    -- Header: handled by ESPUpdateHeaderFrame (screen-space, dynamic width) — hide DecorationRoot version
    if data.Groups.Header then g_vipserver_ESPSetGroupVisible(data.Groups.Header, false) end
    local theme=g_vipserver_ESPTheme(isBot)
    local arcs=data.Groups.Arcs
    if opt.Box then arcs=g_vipserver_ESPBuildArcs(data) end
    if arcs then g_vipserver_ESPApplyGroupTheme(arcs,theme,"Arcs") end
    g_vipserver_ESPSetGroupVisible(arcs,opt.Box==true)
    local health=data.Groups.Health
    if opt.Health then health=g_vipserver_ESPBuildHealth(data) end
    local healthTypeChanged=health and health.ThemeKey~=theme.Key
    if health then g_vipserver_ESPApplyGroupTheme(health,theme,"Health") end
    g_vipserver_ESPSetGroupVisible(health,opt.Health==true)
    if health and opt.Health then
        local filled=math.ceil(g_vipserver_ESPHealthRatio(character)*8-.001)
        if health.Filled~=filled or healthTypeChanged then
            local ok=pcall(function() for i=1,8 do health[i+1].Widget:SetBrushColor(i<=filled and theme.Main or theme.Empty) end end)
            if ok then health.Filled=filled end
        end
    end
    local footer=data.Groups.Footer
    if opt.Distance then footer=g_vipserver_ESPBuildFooter(data) end
    if footer then g_vipserver_ESPApplyGroupTheme(footer,theme,"Footer") end
    g_vipserver_ESPSetGroupVisible(footer,opt.Distance==true)
end

local function g_vipserver_ESPUpdateHeaderFrame(key,head,feet,enabled,isBot)
    local group=g_vipserver_ShotESP.Headers[key]
    if not enabled or not head or not feet then g_vipserver_ESPHideGroup(group) return end
    local h=math.abs(feet.Y-head.Y)
    -- Compact distance scaling.  The bottom edge stays above the head and all
    -- height growth happens upward, so zooming never pushes the plate onto the body.
    local distFactor=math.max(0.45,math.min(1.0,h/110.0))
    local w=math.max(36.0,math.min(220.0,h*0.315))
    local cached=g_vipserver_ShotESP.Names[key] and g_vipserver_ShotESP.Names[key].CachedName or ""
    w=math.max(w,math.min(220.0,(20.0+#tostring(cached)*5.6)*distFactor))
    local hh=math.max(12.0,math.min(44.0,h*0.070))
    local headGap=math.max(4.0,math.min(10.0,h*0.025))
    local cx=head.X
    local b=head.Y-headGap
    local t=b-hh
    local cy=(t+b)*0.5
    local l,r=cx-w*0.5,cx+w*0.5
    local cut=hh*0.28
    -- 25 frame/background widgets + 8 horizontal fill bands per corner.
    -- The bands approximate true triangles without using rotated rectangles,
    -- which were the source of the original black corner leakage.
    local root = g_vipserver_ShotESP.HeaderRoots[key]
    if not root or not g_vipserver_ESPValid(root.Widget) then
        g_vipserver_ESPDestroyGroup(group)
        g_vipserver_ShotESP.Headers[key] = nil
        group = nil
        g_vipserver_ESPDestroyWidgetData(root)
        root = g_vipserver_ESPCreateDecorationRoot("Header")
        g_vipserver_ShotESP.HeaderRoots[key] = root
        if not root then return end
        group=root.Groups.__Header
        root.Groups.__Header=nil
        g_vipserver_ShotESP.Headers[key]=group
        pcall(function() root.Slot:SetZOrder(30) end)
    end
    -- Move 57 header pieces with one parent slot. Width/height changes still
    -- rebuild the exact original geometry with constant stroke thickness.
    local rootY = b
    local moved = not root.X or math.abs(root.X-cx) >= 0.60 or math.abs(root.Y-rootY) >= 0.60
    if moved then
        local ok = pcall(function() root.Slot:SetPosition(g_vipserver_ESPV2(cx,rootY)) end)
        if ok then root.X,root.Y = cx,rootY end
    end
    local theme=g_vipserver_ESPTheme(isBot)
    local ready = group and #group == 57
    if ready then g_vipserver_ESPApplyGroupTheme(group,theme,"Header") end
    if ready and group.Width and math.abs(group.Width-w) < 7.0 and math.abs(group.Height-hh) < 5.0 then
        local healthy = g_vipserver_ESPGroupHealthy(group)
        if healthy then
            for _, piece in ipairs(group) do
                if piece.Drawn then
                    if piece.Visible ~= true then
                        local ok = pcall(function() piece.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible) end)
                        if ok then piece.Visible = true end
                    end
                else g_vipserver_ESPHide(piece) end
            end
            return
        end
    end
    group=g_vipserver_ESPLineGroup(g_vipserver_ShotESP.Headers,key,57,ESP_REAL,root.Widget)
    if not group then return end
    cx, b, t, cy = 0.0, 0.0, -hh, -hh*0.5
    l, r = -w*0.5, w*0.5
    local seg={{l+cut,t,r-cut,t},{r-cut,t,r,t+cut},{r,t+cut,r,b-cut},{r,b-cut,r-cut,b},{r-cut,b,l+cut,b},{l+cut,b,l,b-cut},{l,b-cut,l,t+cut},{l,t+cut,l+cut,t}}
    if not group.HeaderStyled then
        local ok=pcall(function() for i=23,57 do group[i].Slot:SetZOrder(0) end end)
        if ok then group.HeaderStyled=true end
    end
    g_vipserver_ESPApplyGroupTheme(group,theme,"Header")
    -- octagon border
    for i,s in ipairs(seg) do g_vipserver_ESPDrawLine(group[i],s[1],s[2],s[3],s[4],2.0) end
    -- white inner accent lines on top/bottom edges
    g_vipserver_ESPDrawLine(group[9],l+cut*1.05,t,l+w*0.16,t,1.25)
    g_vipserver_ESPDrawLine(group[10],r-w*0.16,t,r-cut*1.05,t,1.25)
    g_vipserver_ESPDrawLine(group[11],l+cut*1.05,b,l+w*0.16,b,1.25)
    g_vipserver_ESPDrawLine(group[12],r-w*0.16,b,r-cut*1.05,b,1.25)
    -- bottom spike
    g_vipserver_ESPDrawLine(group[13],cx-cut*0.7,b,cx,b+cut,2.0)
    g_vipserver_ESPDrawLine(group[14],cx,b+cut,cx+cut*0.7,b,2.0)
    -- chevrons (side arrows)
    local co=cut*0.70
    g_vipserver_ESPDrawLine(group[15],l-co*1.9,cy,l-co*1.25,cy-co,2.2)
    g_vipserver_ESPDrawLine(group[16],l-co*1.9,cy,l-co*1.25,cy+co,2.2)
    g_vipserver_ESPDrawLine(group[17],r+co*1.9,cy,r+co*1.25,cy-co,2.2)
    g_vipserver_ESPDrawLine(group[18],r+co*1.9,cy,r+co*1.25,cy+co,2.2)
    g_vipserver_ESPDrawLine(group[19],l-co*2.8,cy,l-co*2.15,cy-co,2.2)
    g_vipserver_ESPDrawLine(group[20],l-co*2.8,cy,l-co*2.15,cy+co,2.2)
    g_vipserver_ESPDrawLine(group[21],r+co*2.8,cy,r+co*2.15,cy-co,2.2)
    g_vipserver_ESPDrawLine(group[22],r+co*2.8,cy,r+co*2.15,cy+co,2.2)
    -- background: center + left strip + right strip (3-part fill of octagon interior)
    g_vipserver_ESPDrawLine(group[23],l+cut,cy,r-cut,cy,hh)
    g_vipserver_ESPDrawLine(group[24],l,cy,l+cut,cy,hh-2*cut)
    g_vipserver_ESPDrawLine(group[25],r-cut,cy,r,cy,hh-2*cut)
    -- Fill each missing corner triangle with horizontal stepped bands.  Every
    -- band starts inside the diagonal, so black cannot cross the red border.
    local cornerSteps=8
    local bandH=cut/cornerSteps
    for i=1,cornerSteps do
        local inset=(i-1)*bandH
        local topY=t+(i-0.5)*bandH
        local bottomY=b-(i-0.5)*bandH
        local leftStart=l+cut-inset
        local rightEnd=r-cut+inset

        if inset>0.5 then
            g_vipserver_ESPDrawLine(group[25+i],leftStart,topY,l+cut+0.5,topY,bandH)
            g_vipserver_ESPDrawLine(group[33+i],r-cut-0.5,topY,rightEnd,topY,bandH)
            g_vipserver_ESPDrawLine(group[41+i],leftStart,bottomY,l+cut+0.5,bottomY,bandH)
            g_vipserver_ESPDrawLine(group[49+i],r-cut-0.5,bottomY,rightEnd,bottomY,bandH)
        else
            g_vipserver_ESPHide(group[25+i])
            g_vipserver_ESPHide(group[33+i])
            g_vipserver_ESPHide(group[41+i])
            g_vipserver_ESPHide(group[49+i])
        end
    end
    group.Width, group.Height = w, hh
    for _, piece in ipairs(group) do piece.Drawn = piece.Visible == true end
end



local function _aye_read_health_fields(character)
    local hp = character.Health or character.HP or character.CurrentHealth
    local maxHp = character.HealthMax or character.MaxHealth or character.MaxHP
    if not tonumber(hp) and character.GetHealth then hp = character:GetHealth() end
    if not tonumber(maxHp) and character.GetMaxHealth then maxHp = character:GetMaxHealth() end
    return hp, maxHp
end
g_vipserver_ESPHealthRatio = function(character)
    local ok, hp, maxHp = pcall(_aye_read_health_fields, character)
    if not ok then return 1.0 end
    hp, maxHp = tonumber(hp), tonumber(maxHp)
    if not hp or not maxHp or maxHp <= 0 then return 1.0 end
    return math.max(0.0,math.min(1.0,hp/maxHp))
end




local g_vipserver_ESPBones = {
    head={"Head","head","head_01"}, neck={"neck_01","Neck","neck"}, pelvis={"pelvis","Pelvis"},
    ls={"upperarm_l","UpperArm_L","clavicle_l"}, le={"lowerarm_l","LowerArm_L"}, lw={"hand_l","Hand_L"},
    rs={"upperarm_r","UpperArm_R","clavicle_r"}, re={"lowerarm_r","LowerArm_R"}, rw={"hand_r","Hand_R"},
    lh={"thigh_l","Thigh_L","hip_l"}, lk={"calf_l","Calf_L","knee_l"}, la={"foot_l","Foot_L"},
    rh={"thigh_r","Thigh_R","hip_r"}, rk={"calf_r","Calf_R","knee_r"}, ra={"foot_r","Foot_R"}
}
local g_vipserver_ESPBoneLinks={{"head","neck"},{"neck","ls"},{"ls","le"},{"le","lw"},{"neck","rs"},{"rs","re"},{"re","rw"},{"neck","pelvis"},{"pelvis","lh"},{"lh","lk"},{"lk","la"},{"pelvis","rh"},{"rh","rk"},{"rk","ra"}}

-- Cache only the bone-name lookup; world positions and camera projections remain fresh.
local function g_vipserver_ESPBoneScreen(pc, mesh, id, names, cache)
    local cached = cache[id]
    if cached then
        local ok, loc = pcall(function()
            if mesh.GetSocketLocation then return mesh:GetSocketLocation(cached)
            elseif mesh.GetBoneLocation then return mesh:GetBoneLocation(cached) end
        end)
        if ok and loc and tonumber(loc.X) then return g_vipserver_ESPProject(pc,loc) end
        cache[id] = nil
    end
    for _, name in ipairs(names) do
        local ok, loc = pcall(function()
            local exists = nil
            if mesh.DoesSocketExist then exists = mesh:DoesSocketExist(name)
            elseif mesh.GetBoneIndex then exists = (tonumber(mesh:GetBoneIndex(name)) or -1) >= 0 end
            if exists ~= false then
                if mesh.GetSocketLocation then return mesh:GetSocketLocation(name)
                elseif mesh.GetBoneLocation then return mesh:GetBoneLocation(name) end
            end
        end)
        if ok and loc and tonumber(loc.X) then
            cache[id] = name
            return g_vipserver_ESPProject(pc,loc)
        end
    end
    return nil
end

local function g_vipserver_ESPUpdateSkeleton(key, character, pc, enabled, isBot)
    local group = g_vipserver_ShotESP.Skeletons[key]
    if not enabled then g_vipserver_ESPHideGroup(group) return end
    local mesh = nil
    pcall(function() mesh=character.Mesh or (character.GetMesh and character:GetMesh()) end)
    if not g_vipserver_ESPValid(mesh) then g_vipserver_ESPHideGroup(group) return end
    if g_vipserver_ShotESP.BoneMeshes[key] ~= mesh then
        g_vipserver_ShotESP.BoneMeshes[key] = mesh
        g_vipserver_ShotESP.BoneNameCache[key] = {}
        g_vipserver_ShotESP.BonePoints[key] = {}
    end
    local points = g_vipserver_ShotESP.BonePoints[key]
    local cache = g_vipserver_ShotESP.BoneNameCache[key]
    local theme=g_vipserver_ESPTheme(isBot)
    group = g_vipserver_ESPLineGroup(g_vipserver_ShotESP.Skeletons,key,#g_vipserver_ESPBoneLinks,theme.Main)
    if not group then return end
    g_vipserver_ESPApplyGroupTheme(group,theme,"Skeleton")
    for id, names in pairs(g_vipserver_ESPBones) do
        points[id] = g_vipserver_ESPBoneScreen(pc,mesh,id,names,cache)
    end
    local ankle = points.la or points.ra
    local skeletonH = (points.head and ankle) and math.abs(ankle.Y-points.head.Y) or 360.0
    local thickness = math.max(1.0,math.min(2.8,skeletonH*0.0028))
    for i, link in ipairs(g_vipserver_ESPBoneLinks) do
        local a, b = points[link[1]], points[link[2]]
        if a and b then g_vipserver_ESPDrawLine(group[i],a.X,a.Y,b.X,b.Y,thickness)
        else g_vipserver_ESPHide(group[i]) end
    end
end

-- ESP enemy name widget made by VIP Server
local function g_vipserver_ESPCreateNameTag(isBot)
    local canvas = g_vipserver_ESPGetCanvas()
    if not g_vipserver_ESPValid(canvas) then return nil end
    local pooled=ESPWidgetPool.Take(ESPWidgetPool.V2,"NameV2",canvas)
    if pooled then
        local theme=g_vipserver_ESPTheme(isBot)
        g_vipserver_ESPSetTextColor(pooled.Text,theme.Text)
        g_vipserver_ESPSetTextColor(pooled.DistanceText,theme.Text)
        g_vipserver_ESPSetFont(pooled.Text,tonumber(_G.g_vipserver_VIPShotESP.NameFontSize) or 16,0)
        g_vipserver_ESPSetFont(pooled.DistanceText,tonumber(_G.g_vipserver_VIPShotESP.DistanceFontSize) or 20,0)
        pooled.IsBot=isBot;pooled.ContainerVisible=false
        if pooled then return pooled end
    end

    local container, nameText, distanceText = nil, nil, nil
    pcall(function() container = CGame:NewObjectFromPath("/Script/UMG.CanvasPanel", canvas) end)
    if not g_vipserver_ESPValid(container) then return nil end
    pcall(function() nameText = CGame:NewObjectFromPath("/Script/UMG.TextBlock", container) end)
    pcall(function() distanceText = CGame:NewObjectFromPath("/Script/UMG.TextBlock", container) end)
    if not g_vipserver_ESPValid(nameText) or not g_vipserver_ESPValid(distanceText) then
        pcall(function() container:RemoveFromParent() end)
        return nil
    end

    pcall(function()
        nameText:SetText("")
        distanceText:SetText("")
        nameText:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        distanceText:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        if nameText.SetJustification then nameText:SetJustification(1) end
        if nameText.SetRenderTransformPivot then nameText:SetRenderTransformPivot(g_vipserver_ESPV2(.5,.5)) end
        if distanceText.SetJustification then distanceText:SetJustification(1) end
        if distanceText.SetRenderTransformPivot then distanceText:SetRenderTransformPivot(g_vipserver_ESPV2(.5,.5)) end
    end)

    local theme=g_vipserver_ESPTheme(isBot)
    g_vipserver_ESPSetTextColor(nameText, theme.Text)
    g_vipserver_ESPSetTextColor(distanceText, theme.Text)
    g_vipserver_ESPSetFont(nameText, tonumber(_G.g_vipserver_VIPShotESP.NameFontSize) or 16, 0)
    -- Distance labels are intentionally borderless; the larger glyphs provide clarity.
    g_vipserver_ESPSetFont(distanceText, tonumber(_G.g_vipserver_VIPShotESP.DistanceFontSize) or 20, 0)
    local nameSlot, distanceSlot, mainSlot = nil, nil, nil
    pcall(function() nameSlot = container:AddChildToCanvas(nameText) end)
    pcall(function() distanceSlot = container:AddChildToCanvas(distanceText) end)
    if not nameSlot or not distanceSlot then
        pcall(function() container:RemoveFromParent() end)
        return nil
    end
    pcall(function() mainSlot = canvas:AddChildToCanvas(container) end)
    if not mainSlot then
        pcall(function() container:RemoveFromParent() end)
        return nil
    end

    pcall(function()
        mainSlot:SetAutoSize(false)
        mainSlot:SetAlignment(g_vipserver_ESPV2(0.0, 0.0))
        mainSlot:SetZOrder(65)
        nameSlot:SetAutoSize(true)
        nameSlot:SetAlignment(g_vipserver_ESPV2(0.5, 0.5))
        nameSlot:SetZOrder(1)
        distanceSlot:SetAutoSize(true)
        distanceSlot:SetAlignment(g_vipserver_ESPV2(0.5, 0.5))
        distanceSlot:SetZOrder(1)
    end)

    local data={
        Widget = container,
        Text = nameText,
        DistanceText = distanceText,
        TextSlot = nameSlot,
        DistanceSlot = distanceSlot,
        Slot = mainSlot,
        IsBot = isBot
    }
    return ESPWidgetPool.Tag(ESPWidgetPool.V2,"NameV2",canvas,data)
end

-- ESP enemy name and distance made by VIP Server
local function g_vipserver_ESPUpdateNameTag(key, character, headScreen, footScreen, isBot, distance, forceName, forceDistance)
    local showName = _G.g_vipserver_ESPOptions.Name == true
    local showDistance = _G.g_vipserver_ESPOptions.Distance == true
    if forceName~=nil then showName=forceName==true end
    if forceDistance~=nil then showDistance=forceDistance==true end
    local data = g_vipserver_ShotESP.Names[key]
    if not showName and not showDistance then
        if data and data.ContainerVisible~=false and g_vipserver_ESPValid(data.Widget) then pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) data.ContainerVisible=false end
        return
    end
    -- Fix: only cache non-empty resolved names; "" is truthy in Lua so never cache it
    local name = nil
    if showName then
        local cached = data and data.CachedName
        if type(cached) == "string" and #cached > 0 then
            name = cached
        else
            name = g_vipserver_ESPResolvePlayerName(character)
            if data and type(name) == "string" and #name > 0 then
                data.CachedName = name
            end
        end
        -- Fallback label for display only (not cached, so future frames retry)
        if not (type(name) == "string" and #name > 0) then
            name = isBot and "BOT" or "PLAYER"
        end
    else
        name = ""
    end
    if not headScreen then
        if data and g_vipserver_ESPValid(data.Widget) then
            pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
            data.ContainerVisible=false
        end
        return
    end

    if not data or not g_vipserver_ESPValid(data.Widget) then
        g_vipserver_ESPDestroyWidgetData(data)
        data = g_vipserver_ESPCreateNameTag(isBot)
        g_vipserver_ShotESP.Names[key] = data
        -- Only cache real resolved names on creation, not fallback labels
        if data and type(name)=="string" and #name>0 and name~="BOT" and name~="PLAYER" then
            data.CachedName = name
        end
    end
    if not data then return end
    if data.IsBot~=isBot then
        local theme=g_vipserver_ESPTheme(isBot)
        g_vipserver_ESPSetTextColor(data.Text,theme.Text)
        g_vipserver_ESPSetTextColor(data.DistanceText,theme.Text)
        data.IsBot=isBot
    end

    local dist = math.max(0, math.floor((tonumber(distance) or 0) + 0.5))
    local distanceLabel = string.format("%d м", dist)

    local bodyH=(footScreen and math.abs(footScreen.Y-headScreen.Y)) or 120.0
    local charCount=#name
    pcall(function() if utf8 and utf8.len then charCount=utf8.len(name) or charCount end end)
    -- Same compact, bottom-anchored geometry as ESPUpdateHeaderFrame.
    local distFactor=math.max(0.45,math.min(1.0,bodyH/110.0))
    local w=math.max(36.0,math.min(220.0,bodyH*0.315))
    w=math.max(w,math.min(220.0,(20.0+charCount*5.6)*distFactor))
    local hh=math.max(12.0,math.min(44.0,bodyH*0.070))
    local nameScale=math.max(0.45,math.min(1.12,math.min(bodyH/260.0,(w*0.80)/math.max(1.0,charCount*8.4))))
    local distanceScale=math.max(0.45,math.min(1.15,bodyH/210.0))
    local offscreenDistance = forceDistance==true and forceName==false
    if offscreenDistance then distanceScale=math.max(distanceScale,1.00) end

    -- Anchor the lower edge above the head; only the upper edge expands with scale.
    local cx = headScreen.X
    local headGap=math.max(4.0,math.min(10.0,bodyH*0.025))
    local bottomY=headScreen.Y-headGap
    local x = cx - w*0.5
    local y = bottomY-hh

    -- Distance text: strictly below FEET with minimum pixel gap so it never covers the player
    local footY = footScreen and footScreen.Y or (headScreen.Y + bodyH)
    local distGap = math.max(10.0, bodyH * 0.045)
    local distY = (footY - y) + distGap
    local distX = footScreen and (footScreen.X - x) or (w*0.5)

    local nameVisibilityChanged=data.ShowName~=showName
    local distanceVisibilityChanged=data.ShowDistance~=showDistance
    local layoutChanged=not data.LayoutX or math.abs(data.LayoutX-x)>=1.5 or math.abs(data.LayoutY-y)>=1.5 or
        math.abs((data.LayoutW or 0)-w)>=2.0 or math.abs((data.LayoutH or 0)-hh)>=2.0

    local applied = true
    do
        local shownName = showName and name or ""
        local shownDistance = showDistance and distanceLabel or ""
        if data.LastName ~= shownName then
            data.Text:SetText(shownName)
            data.LastName = shownName
        end
        if not data.NameScale or math.abs(data.NameScale-nameScale)>=0.03 then data.Text:SetRenderScale(g_vipserver_ESPV2(nameScale,nameScale)) end
        if not data.DistanceScale or math.abs(data.DistanceScale-distanceScale)>=0.03 then data.DistanceText:SetRenderScale(g_vipserver_ESPV2(distanceScale,distanceScale)) end
        if data.LastDistance ~= shownDistance then
            data.DistanceText:SetText(shownDistance)
            data.LastDistance = shownDistance
        end
        if nameVisibilityChanged then
            data.Text:SetWidgetVisibility(showName and UEnums.ESlateVisibility.HitTestInvisible or UEnums.ESlateVisibility.Collapsed)
        end
        if distanceVisibilityChanged then
            data.DistanceText:SetWidgetVisibility(showDistance and UEnums.ESlateVisibility.HitTestInvisible or UEnums.ESlateVisibility.Collapsed)
        end

        -- Move the container to match the header octagon exactly
        if layoutChanged then
            data.Slot:SetPosition(g_vipserver_ESPV2(x, y))
            data.Slot:SetSize(g_vipserver_ESPV2(w, hh))
        end

        -- Name text centered inside container (matches header box center)
        if data.LayoutW~=w or data.LayoutH~=hh then
            data.TextSlot:SetPosition(g_vipserver_ESPV2(w*0.5, hh*0.5))
        end

        -- Distance text below the header box
        local distChanged = not data.DistX or math.abs(data.DistX-distX)>=1.5 or math.abs((data.DistY or 0)-distY)>=1.5
        if distChanged then
            data.DistanceSlot:SetPosition(g_vipserver_ESPV2(distX, distY))
        end

        if data.ContainerVisible~=true then
            data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        end
    end
    if not applied then return end
    data.ShowName,data.ShowDistance=showName,showDistance
    data.NameScale=nameScale
    data.DistanceScale=distanceScale
    data.LayoutX,data.LayoutY,data.LayoutW,data.LayoutH=x,y,w,hh
    data.DistX,data.DistY=distX,distY
    data.ContainerVisible=true
end

-- ESP enemy scan made by VIP Server
local function g_vipserver_ESPScanEnemies()
    local pc = g_vipserver_ESPGetController()
    local me = g_vipserver_ESPGetLocalCharacter()
    if not pc or not me then g_vipserver_ShotESP.Enemies = {} return nil, 0, 0 end
    local myLoc = ESPShared.GetFrameRecord(me).Location
    if not myLoc then g_vipserver_ShotESP.Enemies = {} return pc, 0, 0 end
    local myTeam = g_vipserver_ESPGetTeamID(me)

    local list = {}
    local realCount, botCount = 0, 0
    local pawns=ESPShared.GetFramePawns()
    pawns = pawns or _G.g_vipserver_TrackedCharacters
    if pawns then
        for _, character in pairs(pawns) do
            if character~=me and ESPShared.GetFrameRecord(character).Alive and ESPShared.Events.Counted(character) then
                local team = g_vipserver_ESPGetTeamID(character)
                -- Fix: only skip as same-team when both IDs are non-zero and equal
                local sameTeam = false
                if myTeam ~= nil and team ~= nil then
                    local tNum, mNum = tonumber(team), tonumber(myTeam)
                    sameTeam = tNum and mNum and tNum > 0 and mNum > 0 and tNum == mNum
                end
                if not sameTeam then
                    local loc = ESPShared.GetFrameRecord(character).Location
                    local dist = ESPShared.DistanceMetersFrom(ESPShared.GetFrameRecord(character),myLoc)
                    if dist <= (tonumber(_G.g_vipserver_VIPShotESP.MaxRangeMeters) or 400.0) then
                        local key = g_vipserver_ESPGetPlayerKey(character)
                        local isBot = g_vipserver_ESPIsBot(character,key)
                        ESPShared.PlayerIsBotCache = ESPShared.PlayerIsBotCache or {}
                        if key ~= nil then ESPShared.PlayerIsBotCache[tostring(key)] = (isBot == true) end
                        if isBot then botCount = botCount + 1 else realCount = realCount + 1 end
                        list[#list+1] = {Character=character, Key=key, IsBot=isBot, Distance=dist}
                    end
                end
            end
        end
    end
    table.sort(list, function(a,b)
        if a.Distance == b.Distance then return a.Key < b.Key end
        return (a.Distance or 99999) < (b.Distance or 99999)
    end)
    g_vipserver_ShotESP.Enemies = list
    return pc, realCount, botCount
end

-- ESP stale widget cleanup made by VIP Server
local function g_vipserver_ESPPrune(active,alive)
    -- Visual caches follow the displayed set. Counting metadata follows alive.
    -- Move header children into their actor-free parent bundle before pruning
    -- either registry; no detached child can follow a different enemy.
    for key,root in pairs(g_vipserver_ShotESP.HeaderRoots) do
        if not active[key] and root.PoolOwner and root.Groups then
            root.Groups.__Header=g_vipserver_ShotESP.Headers[key]
            g_vipserver_ShotESP.Headers[key]=nil
        end
    end
    for _,registry in ipairs({g_vipserver_ShotESP.Lines,g_vipserver_ShotESP.Names,
        g_vipserver_ShotESP.Decorations,g_vipserver_ShotESP.HeaderRoots}) do
        for key,data in pairs(registry) do
            if not active[key] then g_vipserver_ESPDestroyWidgetData(data);registry[key]=nil end
        end
    end
    for _,registry in ipairs({g_vipserver_ShotESP.Boxes,g_vipserver_ShotESP.HealthBars,
        g_vipserver_ShotESP.Skeletons,g_vipserver_ShotESP.Headers,g_vipserver_ShotESP.Footers}) do
        for key,group in pairs(registry) do
            if not active[key] then g_vipserver_ESPDestroyGroup(group);registry[key]=nil end
        end
    end
    for _,registry in ipairs({g_vipserver_ShotESP.BuildStage,g_vipserver_ShotESP.BoneNameCache,
        g_vipserver_ShotESP.BoneMeshes,g_vipserver_ShotESP.BonePoints}) do
        for key in pairs(registry) do if not active[key] then registry[key]=nil end end
    end
    for key in pairs(g_vipserver_ShotESP._BotCache) do if not alive[key] then g_vipserver_ShotESP._BotCache[key]=nil end end
end

ESPShared.Events.Clearers[#ESPShared.Events.Clearers+1]=function(actor)
    ESPShared.Events.ClearIn(g_vipserver_ShotESP,g_vipserver_ESPPrune,actor)
end


-- ============================================================================
-- GRENADE WARNING ESP (EventSystem + ThrowComponent + STExtraGrenadeBase Scan)
-- ============================================================================
local GrenadeESP = {
    Banner = nil,
    BannerSlot = nil,
    Items = {},
    EventActors = {},
    ScannedActors = {},
    Classes = nil,
    NextScanAt = 0,
    ScanCursor = 1,
    CookedPawns = setmetatable({}, {__mode = "k"}),
    HeldComps = setmetatable({}, {__mode = "k"}),
    EventsHooked = false,
    ThrowHooked = false,
}

local function GrenadeExtractID(obj)
    local id = nil
    pcall(function()
        id = tonumber(obj.CurGrenadeID)
        if not id and obj.CurWeaponID then
            id = tonumber(obj.CurWeaponID.TypeSpecificID)
        end
        if not id and type(obj.GetItemDefineID) == "function" then
            local def = obj:GetItemDefineID()
            if def then id = tonumber(def.TypeSpecificID) end
        end
        if not id and obj.ItemDefineID then
            id = tonumber(obj.ItemDefineID.TypeSpecificID)
        end
        if not id then
            id = tonumber(obj.ItemID or obj.ItemId or obj.GrenadeID or obj.WeaponID or (obj.GetWeaponID and obj:GetWeaponID()))
        end
    end)
    return id
end

local function GrenadeExtractName(obj)
    local nm = ""
    pcall(function()
        if type(obj.GetClass) == "function" then
            local cls = obj:GetClass()
            if cls and type(cls.GetName) == "function" then
                nm = tostring(cls:GetName() or "")
            end
        end
        if nm == "" and type(obj.GetName) == "function" then
            nm = tostring(obj:GetName() or "")
        end
    end)
    return nm
end

local function GrenadeClassify(name, isHeldWeapon, itemId)
    local id = tonumber(itemId)
    if id then
        -- Real PUBGM / BGMI TypeSpecificIDs (602001..602004) + legacy 601001..601006
        if id == 602001 or id == 601003 then
            return { kind = "ФЛЕШ", fuse = 2.5, radiusM = 5.0, isMolotov = false }
        elseif id == 602002 or id == 601002 then
            return { kind = "ДЫМ", fuse = 3.0, radiusM = 5.0, isMolotov = false }
        elseif id == 602003 or id == 601001 then
            return { kind = "МОЛИК", fuse = 0, radiusM = 3.5, isMolotov = true }
        elseif id == 602004 or id == 601004 or id == 601005 or id == 601006 then
            return { kind = "ОСКОЛ", fuse = 5.0, radiusM = 6.0, isMolotov = false }
        end
    end
    if type(name) ~= "string" or name == "" then return nil end
    local l = name:lower()
    if not isHeldWeapon then
        if l:find("pickup", 1, true) or l:find("wrapper", 1, true) or l:find("ground", 1, true)
            or l:find("drop", 1, true) or l:find("crate", 1, true) or l:find("box", 1, true)
            or l:find("backpack", 1, true) or l:find("inventory", 1, true)
            or l:find("character", 1, true) or l:find("pawn", 1, true) or l:find("widget", 1, true)
            or l:find("scope", 1, true) or l:find("sight", 1, true) or l:find("suppressor", 1, true)
            or l:find("compensator", 1, true) or l:find("muzzle", 1, true) then
            return nil
        end
    end
    if l:find("molotov", 1, true) or l:find("firebomb", 1, true) or l:find("incendiary", 1, true)
        or l:find("burn", 1, true) or l:find("thermite", 1, true) then
        return { kind = "МОЛИК", fuse = 0, radiusM = 3.5, isMolotov = true }
    elseif l:find("smoke", 1, true) then
        return { kind = "ДЫМ", fuse = 3.0, radiusM = 5.0, isMolotov = false }
    elseif l:find("flash", 1, true) or l:find("stun", 1, true) or l:find("concussion", 1, true) then
        return { kind = "ФЛЕШ", fuse = 2.5, radiusM = 5.0, isMolotov = false }
    elseif l:find("frag", 1, true) or l:find("hegrenade", 1, true) or l:find("shrapnel", 1, true)
        or l:find("projgrenade", 1, true) or l:find("bp_grenade", 1, true) or l:find("grenade", 1, true)
        or l:find("throw", 1, true) then
        return { kind = "ОСКОЛ", fuse = 5.0, radiusM = 6.0, isMolotov = false }
    end
    return nil
end

local function GrenadeIsCooking(pawn, weapon)
    local cooking = false
    pcall(function()
        if weapon.bIsPinPulled == true or weapon.bPullingPin == true or weapon.bIsCooking == true
            or weapon.bPinPulled == true or weapon.bHasPulledPin == true or weapon.bWaitRelease == true then
            cooking = true
        elseif pawn.bIsThrowing == true or pawn.bIsThrowGrenade == true or pawn.bIsCookingGrenade == true then
            cooking = true
        elseif type(weapon.IsPinPulled) == "function" and weapon:IsPinPulled() == true then
            cooking = true
        elseif type(weapon.GetPinPulled) == "function" and weapon:GetPinPulled() == true then
            cooking = true
        end
    end)
    return cooking
end

local function GrenadeGetRemaining(entity, info, firstSeen, now)
    if not info or info.isMolotov then return nil end
    local nativeRem = nil
    pcall(function()
        for _, fn in ipairs({"GetRemainingTimeBeforeExplode", "GetGrenadeRemainingTime", "GetLeftExplodeTime"}) do
            if type(entity[fn]) == "function" then
                local v = tonumber(entity[fn](entity))
                if v and v == v and v > 0.001 and v <= 30.0 then
                    nativeRem = v
                    return
                end
            end
        end
        local prop = tonumber(entity.LeftExplodeTime or entity.ExplodeTime)
        if prop and prop > 0.001 and prop <= 30.0 then
            nativeRem = prop
        end
    end)
    if nativeRem then return nativeRem end
    local fuse = info.fuse or 5.0
    pcall(function()
        local ed = tonumber(entity.EffectDelay)
        if ed and ed > 0.001 and ed <= 30.0 then
            fuse = ed
        else
            local gid = tonumber(entity.CurGrenadeID)
            local utils = rawget(_G, "UAESkillManagerUtils")
            if gid and gid > 0 and type(utils) == "table" and type(utils.GetGrenadeCountDownTime) == "function" then
                local v = tonumber(utils.GetGrenadeCountDownTime(gid))
                if v and v > 0.001 and v <= 30.0 then fuse = v end
            end
        end
    end)
    return math.max(0.0, fuse - (now - firstSeen))
end

local function GrenadeHookEvents()
    if not GrenadeESP.EventsHooked and EventSystem and type(EventSystem.registEvent) == "function" then
        GrenadeESP.EventsHooked = true
        local function onSpawnOrThrow(_, _, arg1, arg2)
            local actor = g_vipserver_ESPValid(arg1) and arg1 or (g_vipserver_ESPValid(arg2) and arg2 or nil)
            if not actor then return end
            local nm = GrenadeExtractName(actor)
            local id = GrenadeExtractID(actor)
            local info = GrenadeClassify(nm, false, id) or { kind = "ОСКОЛ", fuse = 5.0, radiusM = 6.0, isMolotov = false }
            local now = g_vipserver_ESPNow()
            GrenadeESP.EventActors[actor] = { actor = actor, firstSeen = now, info = info }
        end
        local function onDestroy(_, _, arg1, arg2)
            local actor = arg1 or arg2
            if actor then
                GrenadeESP.EventActors[actor] = nil
                GrenadeESP.ScannedActors[actor] = nil
            end
        end
        pcall(function()
            if EVENTTYPE_PLAYER then
                if EVENTID_PLAYEREVENT_GRENADE_BASE_SPAWN then EventSystem:registEvent(EVENTTYPE_PLAYER, EVENTID_PLAYEREVENT_GRENADE_BASE_SPAWN, onSpawnOrThrow) end
                if EVENTID_PLAYEREVENT_GRENADE_BASE_THROW then EventSystem:registEvent(EVENTTYPE_PLAYER, EVENTID_PLAYEREVENT_GRENADE_BASE_THROW, onSpawnOrThrow) end
                if EVENTID_PLAYEREVENT_GRENADE_BASE_DESTROY then EventSystem:registEvent(EVENTTYPE_PLAYER, EVENTID_PLAYEREVENT_GRENADE_BASE_DESTROY, onDestroy) end
                if EVENTID_PLAYEREVENT_WEAPON_ON_GRENADE_EXPLODE then EventSystem:registEvent(EVENTTYPE_PLAYER, EVENTID_PLAYEREVENT_WEAPON_ON_GRENADE_EXPLODE, onDestroy) end
            end
            if EVENTTYPE_INGAME and EVENTID_PROJECTILE_LAUNCH then
                EventSystem:registEvent(EVENTTYPE_INGAME, EVENTID_PROJECTILE_LAUNCH, onSpawnOrThrow)
            end
        end)
    end

    if not GrenadeESP.ThrowHooked then
        GrenadeESP.ThrowHooked = true
        pcall(function()
            local modName = "GameLua.Mod.BaseMod.GamePlay.Component.ThrowComponent.GrenadeThrowComponent"
            local ok, mod = pcall(require, modName)
            if ok and type(mod) == "table" then
                local impl = rawget(mod, "__inner_impl")
                if type(impl) == "table" and type(impl.ReceiveThrowStateChanged) == "function" then
                    mod = impl
                end
                if type(mod.ReceiveThrowStateChanged) == "function" and not rawget(mod, "__AyeGrenadeThrowHooked") then
                    local okSt, states = pcall(import, "EThrowState")
                    local orig = mod.ReceiveThrowStateChanged
                    mod.__AyeGrenadeThrowHooked = true
                    mod.ReceiveThrowStateChanged = function(component, state, ...)
                        local res = table.pack(orig(component, state, ...))
                        pcall(function()
                            if not component then return end
                            local now = g_vipserver_ESPNow()
                            local owner = component.GetOwnerPawn and component:GetOwnerPawn()
                            local id = GrenadeExtractID(component)
                            local info = GrenadeClassify(GrenadeExtractName(component), true, id)
                            if okSt and states then
                                if state == states.Release or state == states.Drop then
                                    GrenadeESP.HeldComps[component] = nil
                                    local proj = component.NewProjectile
                                    if g_vipserver_ESPValid(proj) then
                                        GrenadeESP.EventActors[proj] = {
                                            actor = proj,
                                            firstSeen = now,
                                            info = info or { kind = "ОСКОЛ", fuse = 5.0, radiusM = 6.0, isMolotov = false }
                                        }
                                    end
                                    return
                                end
                            end
                            if g_vipserver_ESPValid(owner) and info then
                                local cooking = okSt and states and (state == states.Prepare or state == states.Aim) or false
                                GrenadeESP.HeldComps[component] = {
                                    pawn = owner,
                                    info = info,
                                    startAt = now,
                                    cooking = cooking
                                }
                            end
                        end)
                        return table.unpack(res, 1, res.n)
                    end
                end
            end
        end)
    end
end

local function GrenadeScanWorldActors(now)
    if now < (GrenadeESP.NextScanAt or 0) then return end
    GrenadeESP.NextScanAt = now + 0.60
    if not GrenadeESP.Classes then
        GrenadeESP.Classes = {}
        for _, clsName in ipairs({"STExtraGrenadeBase", "STProjectileBase"}) do
            local ok, cls = pcall(import, clsName)
            if ok and cls then
                local arr = nil
                pcall(function() arr = slua.Array(cls) end)
                GrenadeESP.Classes[#GrenadeESP.Classes + 1] = { Class = cls, Array = arr }
            end
        end
    end
    if #GrenadeESP.Classes == 0 then return end
    local idx = GrenadeESP.ScanCursor
    local entry = GrenadeESP.Classes[idx]
    GrenadeESP.ScanCursor = (idx % #GrenadeESP.Classes) + 1
    local actors = nil
    pcall(function()
        if Game and type(Game.GetActorsByClass) == "function" then
            actors = Game:GetActorsByClass(entry.Class)
        else
            local GS = import("GameplayStatics")
            local world = g_vipserver_ESPWorld()
            if GS and world and entry.Array then
                actors = GS.GetAllActorsOfClass(world, entry.Class, entry.Array)
            end
        end
    end)
    if not actors then return end
    local n = 0
    pcall(function() n = #actors end)
    if n == 0 and type(actors.Num) == "function" then
        pcall(function() n = actors:Num() end)
    end
    for i = 1, math.min(n, 64) do
        local a = nil
        pcall(function() a = actors[i] or (type(actors.Get) == "function" and actors:Get(i - 1)) end)
        if g_vipserver_ESPValid(a) and not GrenadeESP.EventActors[a] and not GrenadeESP.ScannedActors[a] then
            local nm = GrenadeExtractName(a)
            local id = GrenadeExtractID(a)
            local info = GrenadeClassify(nm, false, id)
            if info then
                local attached = false
                pcall(function()
                    if type(a.GetAttachParentActor) == "function" then
                        attached = g_vipserver_ESPValid(a:GetAttachParentActor())
                    end
                end)
                if not attached then
                    GrenadeESP.ScannedActors[a] = { actor = a, firstSeen = now, info = info }
                end
            end
        end
    end
end

local function GrenadeResetWorldState()
    GrenadeESP.EventActors = {}
    GrenadeESP.ScannedActors = {}
    GrenadeESP.HeldComps = {}
    GrenadeESP.CookedPawns = {}
    GrenadeESP.HeldScanCache = nil
    GrenadeESP.NextScanAt = 0
    GrenadeESP.NextHeldScanAt = 0
    GrenadeESP.NextUpdateAt = 0
end

local function GrenadeResetWidgets()
    GrenadeESP.BannerVisible = false
    if GrenadeESP.Banner and g_vipserver_ESPValid(GrenadeESP.Banner) then
        pcall(_aye_set_vis, GrenadeESP.Banner, UEnums.ESlateVisibility.Collapsed)
    end
    for _, item in ipairs(GrenadeESP.Items) do
        if item.Circle then g_vipserver_ESPHideGroup(item.Circle) end
        if item.InnerCircle then g_vipserver_ESPHideGroup(item.InnerCircle) end
        if item.Radius then g_vipserver_ESPHideGroup(item.Radius) end
        if item.UpperRadius then g_vipserver_ESPHideGroup(item.UpperRadius) end
        if item.Ribs then g_vipserver_ESPHideGroup(item.Ribs) end
        if item.Text and g_vipserver_ESPValid(item.Text) then
            pcall(function() item.Text:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
        end
    end
end

local function GrenadeEnsureBanner(canvas)
    if g_vipserver_ESPValid(GrenadeESP.Banner) then return true end
    local txt, slot = nil, nil
    pcall(function()
        txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock", canvas)
        if not g_vipserver_ESPValid(txt) then return end
        slot = canvas:AddChildToCanvas(txt)
        if not slot then return end
        slot:SetAutoSize(true)
        slot:SetAlignment(g_vipserver_ESPV2(0.5, 0.5))
        slot:SetZOrder(1050)
        g_vipserver_ESPSetFont(txt, 18)
    end)
    if not g_vipserver_ESPValid(txt) or not slot then return false end
    GrenadeESP.Banner = txt
    GrenadeESP.BannerSlot = slot
    return true
end

local function GrenadeEnsureItem(idx, canvas)
    local item = GrenadeESP.Items[idx]
    if item and item.Circle and #item.Circle == 12
        and item.Radius and #item.Radius == 12 and g_vipserver_ESPValid(item.Text) then
        return item
    end
    item = item or {}
    item.Circle = item.Circle or {}
    item.Radius = item.Radius or {}
    item.InnerCircle = item.InnerCircle or {}
    item.UpperRadius = item.UpperRadius or {}
    item.Ribs = item.Ribs or {}
    local red = g_vipserver_ESPColor(1.0, 0.10, 0.10, 0.95)
    local orange = g_vipserver_ESPColor(1.0, 0.28, 0.08, 0.70)
    for i = 1, 12 do
        if not item.Circle[i] or not g_vipserver_ESPValid(item.Circle[i].Widget) then
            item.Circle[i] = g_vipserver_ESPCreateLine(red, canvas)
        end
        if not item.Radius[i] or not g_vipserver_ESPValid(item.Radius[i].Widget) then
            item.Radius[i] = g_vipserver_ESPCreateLine(orange, canvas)
        end
    end
    if not g_vipserver_ESPValid(item.Text) then
        pcall(function()
            local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock", canvas)
            if not g_vipserver_ESPValid(txt) then return end
            local slot = canvas:AddChildToCanvas(txt)
            if not slot then return end
            slot:SetAutoSize(true)
            slot:SetAlignment(g_vipserver_ESPV2(0.5, 0.0))
            slot:SetZOrder(1040)
            g_vipserver_ESPSetFont(txt, 14)
            item.Text = txt
            item.TextSlot = slot
        end)
    end
    GrenadeESP.Items[idx] = item
    return item
end

local function GrenadeUpdate(pc, me, myLoc, canvas, originX, now, hideBots, isFiring)
    if not (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.GrenadeWarning == true) then
        GrenadeResetWidgets()
        return
    end
    local minIv = isFiring and 0.08 or 0.05
    if now >= (GrenadeESP.NextUpdateAt or 0) - 5.0 and now < (GrenadeESP.NextUpdateAt or 0) then
        return
    end
    GrenadeESP.NextUpdateAt = now + minIv
    GrenadeHookEvents()
    if not isFiring then GrenadeScanWorldActors(now) end
    if not myLoc then GrenadeResetWidgets() return end

    local list = {}
    local seenActors = {}
    local myX, myY, myZ = ESPShared.VectorValues(myLoc)
    if not myX then GrenadeResetWidgets() return end

    local function collectActorTable(tbl)
        for a, tr in pairs(tbl) do
            if not g_vipserver_ESPValid(a) or (now - tr.firstSeen) > 12.0 then
                tbl[a] = nil
            elseif not seenActors[a] then
                seenActors[a] = true
                local loc = g_vipserver_ESPActorLocation(a)
                local lx, ly, lz = ESPShared.VectorValues(loc)
                if lx then
                    local dx, dy, dz = lx - myX, ly - myY, lz - myZ
                    local distM = math.sqrt(dx*dx + dy*dy + dz*dz) / 100.0
                    if distM <= 120.0 then
                        local rem = GrenadeGetRemaining(a, tr.info, tr.firstSeen, now)
                        list[#list + 1] = {
                            x = lx, y = ly, z = lz,
                            loc = loc,
                            distM = distM,
                            info = tr.info,
                            rem = rem,
                            cooked = false,
                            holding = false
                        }
                    end
                end
            end
        end
    end

    -- 1. Collect thrown grenades from EventSystem & STExtraGrenadeBase/STProjectileBase scan
    collectActorTable(GrenadeESP.EventActors)
    collectActorTable(GrenadeESP.ScannedActors)

    -- 2. Collect grenades from GrenadeThrowComponent hooks
    local hookedPawns = {}
    for comp, hc in pairs(GrenadeESP.HeldComps) do
        if not g_vipserver_ESPValid(comp) or not g_vipserver_ESPValid(hc.pawn) or (now - hc.startAt) > 12.0 then
            GrenadeESP.HeldComps[comp] = nil
        else
            local loc = g_vipserver_ESPActorLocation(hc.pawn)
            local lx, ly, lz = ESPShared.VectorValues(loc)
            if lx then
                local dx, dy, dz = lx - myX, ly - myY, lz - myZ
                local distM = math.sqrt(dx*dx + dy*dy + dz*dz) / 100.0
                if distM <= 120.0 then
                    hookedPawns[hc.pawn] = true
                    local rem = (hc.cooking and not hc.info.isMolotov) and math.max(0.0, hc.info.fuse - (now - hc.startAt)) or nil
                    list[#list + 1] = {
                        x = lx, y = ly, z = lz,
                        loc = g_vipserver_ESPV3(lx, ly, lz + 55.0),
                        distM = distM,
                        info = hc.info,
                        rem = rem,
                        cooked = hc.cooking,
                        holding = not hc.cooking
                    }
                end
            end
        end
    end

    -- 3. Collect pawns (enemies + self) holding/cooking a grenade (throttled 0.15s)
    local function readPawnWeapon(pawn)
        if pawn.GetCurrentWeapon then
            local w = pawn:GetCurrentWeapon()
            if w then return w end
        end
        if pawn.WeaponManagerComponent then
            return pawn.WeaponManagerComponent.CurrentWeaponReplicated
        end
        return nil
    end

    local heldCache = GrenadeESP.HeldScanCache
    if not heldCache or now < (GrenadeESP.NextHeldScanAt or 0) - 5.0 or now >= (GrenadeESP.NextHeldScanAt or 0) then
        heldCache = {}
        GrenadeESP.HeldScanCache = heldCache
        GrenadeESP.NextHeldScanAt = now + 0.25
        local pawns = ESPShared.GetFramePawns()
        local myTeam = tonumber(me.TeamID) or 0
        local checkedMe = false
        local function checkPawn(pawn)
            if not g_vipserver_ESPValid(pawn) or hookedPawns[pawn] then return end
            local isMe = (pawn == me)
            if isMe then checkedMe = true end
            local pTeam = tonumber(pawn.TeamID) or 0
            if (not isMe) and myTeam > 0 and pTeam > 0 and myTeam == pTeam then return end
            local rec = ESPShared.GetFrameRecord(pawn)
            if not rec or not rec.Alive or not rec.LocationX then return end
            if not isMe and hideBots then
                local key = g_vipserver_ESPGetPlayerKey(pawn)
                if g_vipserver_ESPIsBot(pawn, key) then return end
            end
            local okW, wpn = pcall(readPawnWeapon, pawn)
            if okW and g_vipserver_ESPValid(wpn) then
                local wName = GrenadeExtractName(wpn)
                local itemId = GrenadeExtractID(wpn)
                local info = GrenadeClassify(wName, true, itemId)
                if info then
                    local cooking = GrenadeIsCooking(pawn, wpn)
                    local ck = GrenadeESP.CookedPawns[pawn]
                    if cooking then
                        if not ck or ck.weapon ~= wpn then
                            ck = { weapon = wpn, startAt = now, info = info }
                            GrenadeESP.CookedPawns[pawn] = ck
                        end
                    else
                        GrenadeESP.CookedPawns[pawn] = nil
                        ck = nil
                    end
                    heldCache[#heldCache + 1] = { pawn = pawn, info = info, cooking = cooking, ck = ck }
                else
                    GrenadeESP.CookedPawns[pawn] = nil
                end
            end
        end
        if pawns then
            for _, pawn in pairs(pawns) do checkPawn(pawn) end
        end
        if not checkedMe then checkPawn(me) end
    end

    for i = 1, #heldCache do
        local hc = heldCache[i]
        if g_vipserver_ESPValid(hc.pawn) and not hookedPawns[hc.pawn] then
            local rec = ESPShared.GetFrameRecord(hc.pawn)
            if rec and rec.Alive and rec.LocationX then
                local dx, dy, dz = rec.LocationX - myX, rec.LocationY - myY, rec.LocationZ - myZ
                local distM = math.sqrt(dx*dx + dy*dy + dz*dz) / 100.0
                if distM <= 120.0 then
                    local rem = (hc.cooking and not hc.info.isMolotov and hc.ck) and math.max(0.0, hc.info.fuse - (now - hc.ck.startAt)) or nil
                    GrenadeESP._handPool = GrenadeESP._handPool or {}
                    local handLoc = GrenadeESP._handPool[i] or g_vipserver_ESPV3(0, 0, 0)
                    GrenadeESP._handPool[i] = handLoc
                    handLoc.X, handLoc.Y, handLoc.Z = rec.LocationX, rec.LocationY, rec.LocationZ + 55.0
                    list[#list + 1] = {
                        x = rec.LocationX, y = rec.LocationY, z = rec.LocationZ,
                        loc = handLoc,
                        distM = distM,
                        info = hc.info,
                        rem = rem,
                        cooked = hc.cooking,
                        holding = not hc.cooking
                    }
                end
            end
        end
    end

    if #list == 0 then
        GrenadeResetWidgets()
        return
    end

    if #list > 1 then
        table.sort(list, function(a, b) return a.distM < b.distM end)
    end

    -- 4. Top-screen Crisp Warning Banner (cached color/pos/vis)
    if GrenadeEnsureBanner(canvas) then
        local closest = list[1]
        local msg = #list > 1
            and string.format("ГРАНАТА! %dм (x%d)", math.floor(closest.distM + 0.5), #list)
            or string.format("ГРАНАТА! %dм", math.floor(closest.distM + 0.5))
        if GrenadeESP.LastBannerText ~= msg then
            pcall(GrenadeESP.Banner.SetText, GrenadeESP.Banner, msg)
            GrenadeESP.LastBannerText = msg
        end
        if not GrenadeESP.BannerStyled then
            g_vipserver_ESPSetTextColor(GrenadeESP.Banner, g_vipserver_ESPColor(1.0, 0.22, 0.22, 1.0))
            GrenadeESP.BannerStyled = true
        end
        local bx = math.floor(originX + 0.5)
        if GrenadeESP.LastBannerX ~= bx then
            pcall(GrenadeESP.BannerSlot.SetPosition, GrenadeESP.BannerSlot, g_vipserver_ESPV2(bx, 118))
            GrenadeESP.LastBannerX = bx
        end
        if not GrenadeESP.BannerVisible then
            pcall(_aye_set_vis, GrenadeESP.Banner, UEnums.ESlateVisibility.HitTestInvisible)
            GrenadeESP.BannerVisible = true
        end
    end

    -- 5. Draw up to 4 grenades: lightweight 12-seg circle + 20Hz 12-seg ground ring
    local sx, sy, ox, oy = ESPShared.CanvasTransform(g_vipserver_ShotESP)
    local rawPix = GrenadeESP._tmpPix or g_vipserver_ESPV2(0, 0)
    GrenadeESP._tmpPix = rawPix
    local tmpW = GrenadeESP._tmpVec or g_vipserver_ESPV3(0, 0, 0)
    GrenadeESP._tmpVec = tmpW
    local cos12, sin12 = GrenadeESP._cos8, GrenadeESP._sin8
    if not cos12 then
        cos12, sin12 = {}, {}
        for s = 1, 8 do
            local a = (s - 1) * (2.0 * math.pi / 8.0)
            cos12[s] = math.cos(a)
            sin12[s] = math.sin(a)
        end
        GrenadeESP._cos8, GrenadeESP._sin8 = cos12, sin12
    end

    local doRing = (now >= (GrenadeESP.NextRingAt or 0)) or (now < (GrenadeESP.NextRingAt or 0) - 5.0)
    if doRing then GrenadeESP.NextRingAt = now + 0.05 end

    local maxShow = math.min(#list, 4)
    for idx = 1, maxShow do
        local g = list[idx]
        local item = GrenadeEnsureItem(idx, canvas)
        local pix = ESPShared.ProjectRaw(pc, g.loc, rawPix)
        if pix then
            local scrX, scrY = pix.X * sx + ox, pix.Y * sy + oy
            local radPx = math.max(12.0, math.min(26.0, 170.0 / math.max(4.0, g.distM)))
            for s = 1, 8 do
                local nxt = (s % 8) + 1
                if item.Circle[s] then
                    g_vipserver_ESPDrawLine(
                        item.Circle[s],
                        scrX + cos12[s] * radPx, scrY + sin12[s] * radPx,
                        scrX + cos12[nxt] * radPx, scrY + sin12[nxt] * radPx,
                        2.0
                    )
                end
            end
            for s = 9, 12 do if item.Circle[s] then g_vipserver_ESPHide(item.Circle[s]) end end

            if (not g.holding) and g.distM <= 25.0 then
                if doRing then
                    local rUU = (g.info.radiusM or 5.0) * 100.0
                    local ptsX, ptsY = item._ptsX or {}, item._ptsY or {}
                    item._ptsX, item._ptsY = ptsX, ptsY
                    for s = 1, 8 do
                        tmpW.X = g.x + cos12[s] * rUU
                        tmpW.Y = g.y + sin12[s] * rUU
                        tmpW.Z = g.z
                        local p2 = ESPShared.ProjectRaw(pc, tmpW, rawPix)
                        if p2 then
                            ptsX[s] = p2.X * sx + ox
                            ptsY[s] = p2.Y * sy + oy
                        else
                            ptsX[s] = nil
                        end
                    end
                    for s = 1, 8 do
                        local nxt = (s % 8) + 1
                        if item.Radius[s] then
                            if ptsX[s] and ptsX[nxt] then
                                g_vipserver_ESPDrawLine(item.Radius[s], ptsX[s], ptsY[s], ptsX[nxt], ptsY[nxt], 1.6)
                            else
                                g_vipserver_ESPHide(item.Radius[s])
                            end
                        end
                    end
                    for s = 9, 12 do if item.Radius[s] then g_vipserver_ESPHide(item.Radius[s]) end end
                end
            else
                g_vipserver_ESPHideGroup(item.Radius)
            end

            if item.Text and g_vipserver_ESPValid(item.Text) then
                local prefix = g.cooked and "ГРЕЕТ " or (g.holding and "В РУКЕ " or "")
                local label
                if g.info.isMolotov or g.rem == nil then
                    label = string.format("%s%s %dм", prefix, g.info.kind, math.floor(g.distM + 0.5))
                else
                    label = string.format("%s%s %dм %.1fс", prefix, g.info.kind, math.floor(g.distM + 0.5), g.rem)
                end
                if item.LastLabel ~= label then
                    pcall(item.Text.SetText, item.Text, label)
                    item.LastLabel = label
                end
                local urgent = (not g.info.isMolotov and g.rem and g.rem <= 1.5) and true or false
                local cKey = urgent and "U" or "N"
                if item.LastColorKey ~= cKey then
                    local col = urgent
                        and g_vipserver_ESPColor(1.0, 0.18, 0.18, 1.0)
                        or g_vipserver_ESPColor(1.0, 0.90, 0.25, 1.0)
                    g_vipserver_ESPSetTextColor(item.Text, col)
                    item.LastColorKey = cKey
                end
                local tx, ty = math.floor(scrX + 0.5), math.floor(scrY + radPx + 4.5)
                if not item.LastTX or math.abs(item.LastTX - tx) >= 1 or math.abs(item.LastTY - ty) >= 1 then
                    pcall(item.TextSlot.SetPosition, item.TextSlot, g_vipserver_ESPV2(tx, ty))
                    item.LastTX, item.LastTY = tx, ty
                end
                if not item.TextVisible then
                    pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.HitTestInvisible)
                    item.TextVisible = true
                end
            end
        else
            g_vipserver_ESPHideGroup(item.Circle)
            g_vipserver_ESPHideGroup(item.Radius)
            if item.Text and item.TextVisible and g_vipserver_ESPValid(item.Text) then
                pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.Collapsed)
                item.TextVisible = false
            end
        end
    end
    for idx = maxShow + 1, #GrenadeESP.Items do
        local item = GrenadeESP.Items[idx]
        if item then
            g_vipserver_ESPHideGroup(item.Circle)
            g_vipserver_ESPHideGroup(item.Radius)
            if item.Text and item.TextVisible and g_vipserver_ESPValid(item.Text) then
                pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.Collapsed)
                item.TextVisible = false
            end
        end
    end
end

-- LootBox / KillBox (PlayerTombBox) ESP
local LootBoxESP = {
    Items = {},
    Classes = nil,
    NextScanAt = -999.0,
    CachedBoxes = {}
}

local function LootBoxResetWidgets()
    for _, item in ipairs(LootBoxESP.Items) do
        if item.Lines then g_vipserver_ESPHideGroup(item.Lines) end
        if item.Text and item.TextVisible and g_vipserver_ESPValid(item.Text) then
            pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.Collapsed)
            item.TextVisible = false
        end
    end
end
g_vipserver_ShotESP.ResetLootBox = LootBoxResetWidgets

local function LootBoxEnsureItem(idx, canvas)
    local item = LootBoxESP.Items[idx]
    if item and item.Lines and #item.Lines == 4 and g_vipserver_ESPValid(item.Text) then
        return item
    end
    item = item or {}
    item.Lines = item.Lines or {}
    local col = g_vipserver_ESPColor(1.0, 0.78, 0.15, 0.95)
    for i = 1, 4 do
        if not item.Lines[i] or not g_vipserver_ESPValid(item.Lines[i].Widget) then
            item.Lines[i] = g_vipserver_ESPCreateLine(col, canvas)
        end
    end
    if not g_vipserver_ESPValid(item.Text) then
        pcall(function()
            local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock", canvas)
            if not g_vipserver_ESPValid(txt) then return end
            local slot = canvas:AddChildToCanvas(txt)
            if not slot then return end
            slot:SetAutoSize(true)
            slot:SetAlignment(g_vipserver_ESPV2(0.5, 0.0))
            slot:SetZOrder(1035)
            g_vipserver_ESPSetFont(txt, 13)
            g_vipserver_ESPSetTextColor(txt, g_vipserver_ESPColor(1.0, 0.85, 0.25, 1.0))
            item.Text = txt
            item.TextSlot = slot
        end)
    end
    LootBoxESP.Items[idx] = item
    return item
end

local function LootBoxScanWorld(now)
    if now < (LootBoxESP.NextScanAt or 0) and now >= (LootBoxESP.NextScanAt or 0) - 5.0 then
        return
    end
    LootBoxESP.NextScanAt = now + 0.90
    if not LootBoxESP.Classes then
        LootBoxESP.Classes = {}
        local seenCls = {}
        for _, clsName in ipairs({"PlayerTombBox", "/Script/ShadowTrackerExtra.PlayerTombBox", "STExtraTombBox"}) do
            local ok, cls = pcall(import, clsName)
            if ok and cls and not seenCls[cls] then
                seenCls[cls] = true
                LootBoxESP.Classes[#LootBoxESP.Classes + 1] = cls
            end
        end
    end
    local world = g_vipserver_ESPWorld()
    if not world then return end
    local gs = LootBoxESP.GS
    if not gs then
        local okGS, mod = pcall(import, "GameplayStatics")
        if okGS and mod then gs = mod; LootBoxESP.GS = mod end
    end
    if not gs or type(gs.GetAllActorsOfClass) ~= "function" then return end
    local found, seen = {}, {}
    for _, cls in ipairs(LootBoxESP.Classes) do
        local ok, actors = pcall(gs.GetAllActorsOfClass, world, cls)
        if not ok or not actors then
            ok, actors = pcall(gs.GetAllActorsOfClass, gs, world, cls)
        end
        if ok and actors then
            local count = 0
            pcall(function()
                count = type(actors.Num) == "function" and actors:Num() or #actors
            end)
            count = math.min(tonumber(count) or 0, 128)
            for i = 1, count do
                local a = nil
                pcall(function() a = actors[i] or (type(actors.Get) == "function" and actors:Get(i - 1)) end)
                if g_vipserver_ESPValid(a) and not seen[a] then
                    seen[a] = true
                    found[#found + 1] = a
                end
            end
        end
    end
    LootBoxESP.CachedBoxes = found
end

local function LootBoxUpdate(pc, me, myLoc, canvas, now)
    local opt = _G.g_vipserver_ESPOptions
    if not opt or opt.LootBox ~= true then
        LootBoxResetWidgets()
        return
    end
    if not myLoc then LootBoxResetWidgets() return end
    local myX, myY, myZ = ESPShared.VectorValues(myLoc)
    if not myX then LootBoxResetWidgets() return end

    LootBoxScanWorld(now)
    local function isRealPlayerBox(box)
        local isReal = true
        pcall(function()
            local clsName = ""
            if type(box.GetClass) == "function" then
                local cls = box:GetClass()
                if cls and type(cls.GetName) == "function" then clsName = tostring(cls:GetName() or "") end
            end
            local objName = type(box.GetName) == "function" and tostring(box:GetName() or "") or ""
            local combined = (clsName .. " " .. objName):lower()
            for _, kw in ipairs({"monster", "zombie", "dog", "hound", "boss", "pve", "scavenger", "mutant", "creature", "npc", "ai_", "bot_"}) do
                if combined:find(kw, 1, true) then isReal = false; return end
            end
            if box.bIsAI == true or box.bIsABot == true then isReal = false; return end
            if type(box.IsBot) == "function" then
                local okB, bVal = pcall(box.IsBot, box)
                if okB and bVal == true then isReal = false; return end
            elseif box.IsBot == true then
                isReal = false; return
            end
            local owner = box.OwnerPawn or box.OwnerCharacter
            if owner and g_vipserver_ESPValid(owner) then
                if g_vipserver_ESPIsBot(owner, g_vipserver_ESPGetPlayerKey(owner)) then
                    isReal = false; return
                end
            end
            local pk = box.PlayerKey or box.OwnerPlayerKey
            if pk ~= nil and ESPShared.PlayerIsBotCache and ESPShared.PlayerIsBotCache[tostring(pk)] == true then
                isReal = false; return
            end
            local uid = box.PlayerUID or box.UID
            if uid ~= nil and tonumber(uid) == 0 then
                isReal = false; return
            end
        end)
        return isReal
    end

    local list = {}
    for _, box in ipairs(LootBoxESP.CachedBoxes) do
        if g_vipserver_ESPValid(box) and isRealPlayerBox(box) then
            local okLoc, loc = pcall(box.K2_GetActorLocation, box)
            if okLoc and loc then
                local bx, by, bz = ESPShared.VectorValues(loc)
                if bx and (bx ~= 0 or by ~= 0 or bz ~= 0) then
                    local dx, dy, dz = bx - myX, by - myY, bz - myZ
                    local distM = math.sqrt(dx * dx + dy * dy + dz * dz) / 100.0
                    if distM <= 250.0 then
                        local ownerName = ""
                        pcall(function()
                            local nm = box.PlayerName or box.OwnerName
                            if type(nm) == "string" and nm ~= "" then ownerName = nm end
                        end)
                        list[#list + 1] = {
                            loc = g_vipserver_ESPV3(bx, by, bz + 35.0),
                            distM = distM,
                            ownerName = ownerName
                        }
                    end
                end
            end
        end
    end

    if #list == 0 then
        LootBoxResetWidgets()
        return
    end
    if #list > 1 then
        table.sort(list, function(a, b) return a.distM < b.distM end)
    end

    local sx, sy, ox, oy = ESPShared.CanvasTransform(g_vipserver_ShotESP)
    local rawPix = LootBoxESP._tmpPix or g_vipserver_ESPV2(0, 0)
    LootBoxESP._tmpPix = rawPix
    local maxShow = math.min(#list, 16)
    for idx = 1, maxShow do
        local b = list[idx]
        local item = LootBoxEnsureItem(idx, canvas)
        local pix = ESPShared.ProjectRaw(pc, b.loc, rawPix)
        if pix then
            local cx, cy = pix.X * sx + ox, pix.Y * sy + oy
            local r = math.max(7.0, math.min(16.0, 140.0 / math.max(5.0, b.distM)))
            if item.Lines[1] then g_vipserver_ESPDrawLine(item.Lines[1], cx, cy - r, cx + r, cy, 1.8) end
            if item.Lines[2] then g_vipserver_ESPDrawLine(item.Lines[2], cx + r, cy, cx, cy + r, 1.8) end
            if item.Lines[3] then g_vipserver_ESPDrawLine(item.Lines[3], cx, cy + r, cx - r, cy, 1.8) end
            if item.Lines[4] then g_vipserver_ESPDrawLine(item.Lines[4], cx - r, cy, cx, cy - r, 1.8) end
            if item.Text and g_vipserver_ESPValid(item.Text) then
                local label = (b.ownerName ~= "")
                    and string.format("ЯЩИК [%s] %dм", b.ownerName, math.floor(b.distM + 0.5))
                    or string.format("ЯЩИК %dм", math.floor(b.distM + 0.5))
                if item.LastLabel ~= label then
                    pcall(item.Text.SetText, item.Text, label)
                    item.LastLabel = label
                end
                local tx, ty = math.floor(cx + 0.5), math.floor(cy + r + 3.5)
                if not item.LastTX or math.abs(item.LastTX - tx) >= 1 or math.abs(item.LastTY - ty) >= 1 then
                    pcall(item.TextSlot.SetPosition, item.TextSlot, g_vipserver_ESPV2(tx, ty))
                    item.LastTX, item.LastTY = tx, ty
                end
                if not item.TextVisible then
                    pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.HitTestInvisible)
                    item.TextVisible = true
                end
            end
        else
            g_vipserver_ESPHideGroup(item.Lines)
            if item.Text and item.TextVisible and g_vipserver_ESPValid(item.Text) then
                pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.Collapsed)
                item.TextVisible = false
            end
        end
    end
    for idx = maxShow + 1, #LootBoxESP.Items do
        local item = LootBoxESP.Items[idx]
        if item then
            g_vipserver_ESPHideGroup(item.Lines)
            if item.Text and item.TextVisible and g_vipserver_ESPValid(item.Text) then
                pcall(_aye_set_vis, item.Text, UEnums.ESlateVisibility.Collapsed)
                item.TextVisible = false
            end
        end
    end
end

-- ESP main HUD update made by VIP Server
local function g_vipserver_ESPUpdate()
    local opt = _G.g_vipserver_ESPOptions
    local anyEnabled = opt and (opt.Name or opt.Line or opt.Box or opt.Health or opt.Distance or opt.Skeleton or opt.Counter or opt.GrenadeWarning or opt.LootBox)
    if not ((_G.LicenseValid == true)) or not _G.g_vipserver_VIPShotESP.Enabled or not anyEnabled then
        if not g_vipserver_ShotESP.Disabled then g_vipserver_ESPResetWidgets() end
        g_vipserver_ShotESP.Disabled = true
        return
    end
    g_vipserver_ShotESP.Disabled = false
    local isV2 = (opt.ESPv2 == true)
    local buildBudget = isV2 and 36 or (tonumber(_G.g_vipserver_VIPShotESP.WidgetBuildBudget) or 24)
    if buildBudget ~= buildBudget or buildBudget == math.huge then buildBudget = 96 end
    g_vipserver_ShotESP.BuildRemaining = math.max(1, math.floor(buildBudget))
    _G.g_vipserver_VIPShotESP.MaxRendered = 14

    local world = g_vipserver_ESPWorld()
    ESPShared.Events.WorldChanged(world)
    if world ~= g_vipserver_ShotESP.LastWorld then
        g_vipserver_ESPResetWidgets()
        GrenadeResetWorldState()
        _G.AimTouchVisCache = {}
        if _G.Aye641AimV3 then
            _G.Aye641AimV3.VisibilityCache = {}
            _G.Aye641AimV3.StickyTarget = nil
            _G.Aye641AimV3.Filter = nil
            _G.Aye641AimV3.TargetCache = nil
        end
        g_vipserver_ShotESP.LastWorld = world
        g_vipserver_ShotESP.LastScanClock = -999.0
        g_vipserver_ShotESP.LastTransformClock = -999.0
        g_vipserver_ShotESP.TracerOrigin = nil
    end

    if g_vipserver_ShotESP.Canvas and not g_vipserver_ESPValid(g_vipserver_ShotESP.Canvas) then
        g_vipserver_ESPResetWidgets()
    end
    local canvas = g_vipserver_ESPGetCanvas()
    if not canvas then return end
    local now = g_vipserver_ESPNow()
    g_vipserver_ShotESP.Now = now
    if now < g_vipserver_ShotESP.LastScanClock then
        g_vipserver_ShotESP.LastScanClock = -999.0
        g_vipserver_ShotESP.LastTransformClock = -999.0
    end
    local pc = g_vipserver_ESPGetController()
    local me = g_vipserver_ESPGetLocalCharacter()
    if pc ~= g_vipserver_ShotESP.LastController or me ~= g_vipserver_ShotESP.LastPawn then
        g_vipserver_ESPResetWidgets()
        g_vipserver_ShotESP.LastController, g_vipserver_ShotESP.LastPawn = pc,me
        canvas = g_vipserver_ESPGetCanvas()
        if not canvas then return end
    end
    if not pc or not me then return end
    local myLoc = ESPShared.GetFrameRecord(me).Location
    local realCount, botCount = nil, nil
    local scanIv = isV2 and 0.25 or (tonumber(_G.g_vipserver_VIPShotESP.ScanInterval) or 0.65)
    if (now - g_vipserver_ShotESP.LastScanClock) >= scanIv then
        pc, realCount, botCount = g_vipserver_ESPScanEnemies()
        g_vipserver_ShotESP.LastScanClock = now
        g_vipserver_ShotESP.RealCount, g_vipserver_ShotESP.BotCount = realCount, botCount
    end
    pc = pc or g_vipserver_ESPGetController()
    if not pc then return end

    local txIv = isV2 and 0.40 or (tonumber(_G.g_vipserver_VIPShotESP.TransformInterval) or 1.2)
    if (now - (g_vipserver_ShotESP.LastTransformClock or -999.0)) >= txIv then
        g_vipserver_ESPUpdateCanvasTransform(pc)
        local cw,ch=g_vipserver_ESPGetCanvasLocalSize()
        if cw and ch then g_vipserver_ShotESP.ViewportW,g_vipserver_ShotESP.ViewportH=cw,ch end
        local rw,rh=g_vipserver_ESPViewport(pc)
        g_vipserver_ShotESP.RawViewportW,g_vipserver_ShotESP.RawViewportH=rw,rh
        g_vipserver_ShotESP.LastTransformClock = now
    end

    local rawW,rawH=ESPShared.ViewSize(pc)
    -- The tracer uses the physical viewport midpoint in canvas coordinates.
    local canvasScaleX=ESPShared.SafeNumber(g_vipserver_ShotESP.CanvasScaleX,1.0,0.00001,100)
    local canvasScaleY=ESPShared.SafeNumber(g_vipserver_ShotESP.CanvasScaleY,1.0,0.00001,100)
    local canvasOffsetX=ESPShared.SafeNumber(g_vipserver_ShotESP.CanvasOffsetX,0.0,-1e7,1e7)
    local canvasOffsetY=ESPShared.SafeNumber(g_vipserver_ShotESP.CanvasOffsetY,0.0,-1e7,1e7)
    -- Keep the tracer origin at the previous HUD anchor position.
    local originCenter = g_vipserver_ESPV2(
        (rawW*0.5)*canvasScaleX+canvasOffsetX,
        82.0
    )
    local active,alive=g_vipserver_ShotESP.Active,g_vipserver_ShotESP.Alive
    g_vipserver_ShotESP.RealCount,g_vipserver_ShotESP.BotCount=g_vipserver_ESPFilterEnemies(
        g_vipserver_ShotESP.Enemies,myLoc,_G.g_vipserver_VIPShotESP.MaxRangeMeters,alive,opt.HideBots==true)

    local isFiringNow = (me.bIsWeaponFiring == true)
    if not isFiringNow and me.WeaponManagerComponent then
        isFiringNow = (me.WeaponManagerComponent.bIsWeaponFiring == true)
    end

    if opt.Counter then
        if not isFiringNow then
            ChetanCounter.Update(g_vipserver_ShotESP.RealCount or 0,
                g_vipserver_ShotESP.BotCount or 0, canvas, originCenter.X, 36.0)
        end
    else
        ChetanCounter.Hide()
    end

    pcall(GrenadeUpdate, pc, me, myLoc, canvas, originCenter.X, now, opt.HideBots == true, isFiringNow)
    if not isFiringNow then
        pcall(LootBoxUpdate, pc, me, myLoc, canvas, now)
    end

    local detailedEnabled=opt.Name or opt.Line or opt.Box or opt.Health or opt.Distance or opt.Skeleton
    if not detailedEnabled then
        for key in pairs(active) do active[key]=nil end
        g_vipserver_ESPPrune(active,alive)
        return
    end

    for key in pairs(active) do active[key]=nil end
    local configuredMax=math.floor(ESPShared.SafeNumber(_G.g_vipserver_VIPShotESP.MaxRendered,14,1,64))
    if isFiringNow and #g_vipserver_ShotESP.Enemies > 1 then
        table.sort(g_vipserver_ShotESP.Enemies, function(a, b)
            return (a.Distance or 999999) < (b.Distance or 999999)
        end)
    end
    local maxRendered = isFiringNow and math.min(configuredMax, 3) or configuredMax
    local renderedCount=0
    local ESP_KNOCKED_LINE = g_vipserver_ESPColor(1.0, 0.12, 0.12, 0.98)
    for index,item in ipairs(g_vipserver_ShotESP.Enemies) do
        if renderedCount>=maxRendered then break end
        local c,key=item.Character,item.Key
        local headScreen,footScreen,onScreen=ESPShared.Events.Project(pc,c,g_vipserver_ShotESP)
        if onScreen then
            if renderedCount<maxRendered then
                renderedCount=renderedCount+1
                active[key] = true
                local buildStage=g_vipserver_ShotESP.BuildStage[key] or 1
                local isKnocked = ESPShared.Events.IsKnocked(c, ESPShared.GetFrameRecord(c))
                local theme = g_vipserver_ESPTheme(item.IsBot)
                local color = isKnocked and ESP_KNOCKED_LINE or theme.Main
                local line = g_vipserver_ShotESP.Lines[key]

                local colorKey = isKnocked and "KNOCKED" or theme.Key
                if opt.Line and (not line or not g_vipserver_ESPValid(line.Widget)) then
                    g_vipserver_ESPDestroyWidgetData(line)
                    line = g_vipserver_ESPCreateLine(color)
                    if line then line.ColorKey = colorKey end
                    g_vipserver_ShotESP.Lines[key] = line
                elseif opt.Line and line and line.ColorKey ~= colorKey then
                    pcall(function() line.Widget:SetBrushColor(color) end)
                    line.ColorKey = colorKey
                end

                if opt.Line and line then
                    local tracerTarget = headScreen or footScreen
                    if tracerTarget then
                        g_vipserver_ESPDrawLine(
                            line,
                            originCenter.X, originCenter.Y,
                            tracerTarget.X, tracerTarget.Y,
                            tonumber(_G.g_vipserver_VIPShotESP.TracerThickness) or 1.80
                        )
                    end
                elseif line then g_vipserver_ESPHide(line) end

                g_vipserver_ESPUpdateDecoration(key,c,headScreen,footScreen,opt,buildStage,item.IsBot)
                g_vipserver_ESPUpdateNameTag(key,c,headScreen,footScreen,item.IsBot,item.Distance)
                -- Header frame: dynamic per-frame update (fills, corner fills, scale with name)
                g_vipserver_ESPUpdateHeaderFrame(key,headScreen,footScreen,opt.Name==true,item.IsBot)

                -- Adaptive skeleton stagger: %3 when >6 close-fight targets, %2 otherwise
                local showSkel = (opt.Skeleton == true) and ((tonumber(item.Distance) or 0) <= 220.0)
                local upd = g_vipserver_ESPDiagnostics.Updates or 0
                local skelDue = (not showSkel) or (not g_vipserver_ShotESP.Skeletons[key])
                    or (#g_vipserver_ShotESP.Enemies > 6 and ((index + upd) % 3 == 0) or ((index + upd) % 2 == 0))
                if skelDue then
                    g_vipserver_ESPUpdateSkeleton(key, c, pc, showSkel, item.IsBot)
                end
                g_vipserver_ShotESP.BuildStage[key]=math.min(5,buildStage+1)

            end
        end
    end
    g_vipserver_ShotESP.LastRenderedCount = renderedCount
    g_vipserver_ESPPrune(active,alive)
end

-- One pending render chain. Menu refreshes invalidate/wake it rather than
-- drawing synchronously multiple times in the same frame.
local g_vipserver_ESPRunnerToken={}
if type(_G.__VIPShotESPCleanup) == "function" then pcall(_G.__VIPShotESPCleanup) end
_G.__VIPShotESPRunner=g_vipserver_ESPRunnerToken
_G.__VIPShotESPCleanup=function()
    g_vipserver_ESPResetWidgets()
    local f=_G.LunarFeatures
    if f then
        if _G.XthrlenConfig then _G.XthrlenConfig.AimTouchEnable=false end
        f.AimLastClock=nil
    end
end
local g_vipserver_ESPDiagnostics={Updates=0,Errors=0,LastError=nil}
_G.g_vipserver_ESPDiagnostics=g_vipserver_ESPDiagnostics
local g_vipserver_ESPTicker=nil
pcall(function() g_vipserver_ESPTicker=require("common.time_ticker") end)
local g_vipserver_ESPTick
local function g_vipserver_ESPSchedule(delay)
    delay=ESPShared.SafeNumber(delay,0.50,0.001,0.50)
    if _G.__VIPShotESPRunner~=g_vipserver_ESPRunnerToken then return end
    if not g_vipserver_ESPTicker or not g_vipserver_ESPTicker.AddTimerOnce then
        g_vipserver_ESPDiagnostics.LastError="common.time_ticker.AddTimerOnce unavailable"
        return
    end
    local serial=(g_vipserver_ESPRunnerToken.Serial or 0)+1
    g_vipserver_ESPRunnerToken.Serial=serial
    g_vipserver_ESPRunnerToken.Due=g_vipserver_ESPNow()+delay
    local ok, err=pcall(g_vipserver_ESPTicker.AddTimerOnce,delay,function()
        if _G.__VIPShotESPRunner~=g_vipserver_ESPRunnerToken
            or g_vipserver_ESPRunnerToken.Serial~=serial then return end
        g_vipserver_ESPRunnerToken.Due=nil
        g_vipserver_ShotESP.TimerClock=g_vipserver_ShotESP.TimerClock+delay
        g_vipserver_ESPTick()
    end)
    if not ok or err==false then
        g_vipserver_ESPRunnerToken.Due=nil
        g_vipserver_ESPDiagnostics.Errors=g_vipserver_ESPDiagnostics.Errors+1
        g_vipserver_ESPDiagnostics.LastError=tostring(err)
    end
end
g_vipserver_ESPTick=function()
    local token=g_vipserver_ESPRunnerToken
    if _G.__VIPShotESPRunner~=token then return end
    local now=g_vipserver_ESPNow()
    local profiling=_G.g_vipserver_VIPShotESP.Profile and os and type(os.clock)=="function"
    local callbackStarted=profiling and os.clock() or nil
    ESPShared.Frame.Begin(now)
    local F=_G.LunarFeatures
    if F then F.TimerClock=g_vipserver_ShotESP.TimerClock end
    if not token.RenderDue or now>=token.RenderDue-0.000001 or (token.LastRenderClock and now<token.LastRenderClock) then
        local previous=g_vipserver_ESPDiagnostics.LastTickSeconds
        if previous and now>previous then g_vipserver_ESPDiagnostics.UpdateHz=1/(now-previous) end
        g_vipserver_ESPDiagnostics.LastTickSeconds=now
        local started=profiling and os.clock() or nil
        local ok,err=pcall(g_vipserver_ESPUpdate)
        g_vipserver_ESPDiagnostics.LastUpdateOK=ok
        g_vipserver_ESPDiagnostics.Updates=g_vipserver_ESPDiagnostics.Updates+1
        if not ok then
            g_vipserver_ESPDiagnostics.Errors=g_vipserver_ESPDiagnostics.Errors+1
            g_vipserver_ESPDiagnostics.LastError=tostring(err)
        end
        if started then
            local elapsed=os.clock()-started
            g_vipserver_ESPDiagnostics.LastUpdateCPUSeconds=elapsed
            g_vipserver_ESPDiagnostics.MaxUpdateCPUSeconds=math.max(elapsed,g_vipserver_ESPDiagnostics.MaxUpdateCPUSeconds or 0)
        end
        local o=_G.g_vipserver_ESPOptions or {}
        local enabled=_G.g_vipserver_VIPShotESP.Enabled and (_G.LicenseValid == true)
        local detailed=enabled and (o.Name or o.Line or o.Box or o.Health or o.Distance or o.Skeleton or o.GrenadeWarning)
        local closeHeavy = (g_vipserver_ShotESP.LastRenderedCount or 0) >= 7
        local interval=(o.ESPv2 == true) and (closeHeavy and (1/45) or (1/60)) or (tonumber(_G.g_vipserver_VIPShotESP.UpdateInterval) or 0.038)
        if not detailed then interval=enabled and math.max(0.05,tonumber(_G.g_vipserver_VIPShotESP.ScanInterval) or 0.35) or 0.50 end
        if interval~=interval or math.abs(interval)==math.huge or interval<=0 then interval=1/60 end
        token.LastRenderClock=now
        token.RenderDue=now+math.max(0.001,interval)
    end
    if profiling then g_vipserver_ESPDiagnostics.LastPumpCPUSeconds=0 end
    if F and F.Pump and not F.Token.Stopped then
        local pumpStarted=profiling and os.clock() or nil
        local ok,err=pcall(F.Pump,now)
        if not ok then F.Error("Scheduler",err) end
        if pumpStarted then
            local elapsed=os.clock()-pumpStarted
            g_vipserver_ESPDiagnostics.LastPumpCPUSeconds=elapsed
            g_vipserver_ESPDiagnostics.MaxPumpCPUSeconds=math.max(elapsed,g_vipserver_ESPDiagnostics.MaxPumpCPUSeconds or 0)
        end
    end
    ESPShared.Frame.Finish()
    local after=g_vipserver_ESPNow()
    local interval=math.max(0.001,token.RenderDue-after)
    if F and F.NextInterval and not F.Token.Stopped then interval=math.min(interval,F.NextInterval(after)) end
    g_vipserver_ESPSchedule(interval)
    if callbackStarted then
        local elapsed=os.clock()-callbackStarted
        g_vipserver_ESPDiagnostics.LastCallbackCPUSeconds=elapsed
        g_vipserver_ESPDiagnostics.MaxCallbackCPUSeconds=math.max(elapsed,g_vipserver_ESPDiagnostics.MaxCallbackCPUSeconds or 0)
        g_vipserver_ESPDiagnostics.TotalCallbackCPUSeconds=(g_vipserver_ESPDiagnostics.TotalCallbackCPUSeconds or 0)+elapsed
        g_vipserver_ESPDiagnostics.CallbackSamples=(g_vipserver_ESPDiagnostics.CallbackSamples or 0)+1
    end
end


_G.g_vipserver_VIPShotESPForceRefresh = function()
    if _G.__VIPShotESPRunner~=g_vipserver_ESPRunnerToken then return end
    g_vipserver_ESPRunnerToken.RenderDue=nil
    g_vipserver_ShotESP.LastScanClock = -999.0
    g_vipserver_ShotESP.LastTransformClock = -999.0
    local due=g_vipserver_ESPRunnerToken.Due
    if not due or due-g_vipserver_ESPNow()>0.002 then g_vipserver_ESPSchedule(0.001) end
end



-- Adapter for donor's V2 ESP and premium Aim. The original script remains the
-- sole owner of license verification, telemetry and anti-cheat bypasses.
local F={Token={Stopped=false},Diagnostics={Errors=0},TimerClock=0}
_G.LunarFeatures=F
_G.LunarFeatureSettings=_G.LunarFeatureSettings or {}
F.Settings=_G.LunarFeatureSettings
local S=F.Settings
local function number(value,lo,hi,fallback)
    local n=tonumber(value)
    if not n or n~=n or n==math.huge or n==-math.huge then n=fallback end
    return math.floor(math.max(lo,math.min(hi,n))+0.5)
end
F.Clamp=number
S.AimEnabled=(S.AimEnabled==true)
S.AimSpeed=number(S.AimSpeed,1,200,100)
S.AimTarget=number(S.AimTarget,1,3,1)
S.WallEnabled=S.WallEnabled==true
S.WallVisible=number(S.WallVisible,1,7,1)
S.WallOccluded=number(S.WallOccluded,1,7,2)
S.MortarEnabled=false
S.MagicEnabled=(S.MagicEnabled==true)
S.MagicScale=number(S.MagicScale,50,200,100)
S.AimFOVVisible=(S.AimFOVVisible~=false)
S.MagicFOVVisible=(S.MagicFOVVisible~=false)
S.AimCircle=number(S.AimCircle,120,240,120)
-- Read donor premium aim preferences from the same settings storage as ESP V2.
if io and io.open then
    for _,path in ipairs(g_vipserver_ESPSettingsPaths()) do
        local ok,file=pcall(io.open,path,"r")
        if ok and file then
            local readOk,content=pcall(function() return file:read("*a") end)
            pcall(function() file:close() end)
            if readOk and type(content)=="string" then
                local enabled=content:match("AimEnabled%s*=%s*(%a+)")
                if enabled=="true" or enabled=="false" then S.AimEnabled=enabled=="true" end
                local speed=content:match("AimSpeed%s*=%s*([%d%.%-]+)")
                if speed then S.AimSpeed=number(speed,1,200,S.AimSpeed) end
                local target=content:match("AimTarget%s*=%s*([%d%.%-]+)")
                if target then S.AimTarget=number(target,1,3,S.AimTarget) end
                local wall=content:match("WallEnabled%s*=%s*(%a+)")
                if wall=="true" or wall=="false" then S.WallEnabled=wall=="true" end
                for _,field in ipairs({"WallVisible","WallOccluded"}) do
                    local value=content:match(field.."%s*=%s*([%d%.%-]+)")
                    if value then S[field]=number(value,1,7,S[field]) end
                end
                for _,field in ipairs({"MagicEnabled","AimFOVVisible","MagicFOVVisible"}) do
                    local value=content:match("%f[%w_]"..field.."%s*=%s*(%a+)")
                    if value=="true" or value=="false" then S[field]=value=="true" end
                end
                local circleValue=content:match("%f[%w_]AimCircle%s*=%s*([%d%.%-]+)")
                if circleValue then S.AimCircle=number(circleValue,120,240,S.AimCircle) end
                break
            end
        end
    end
end
S.AimEnabled=false
F.Now=function() return g_vipserver_ESPNow() end
F.Error=function(area,err)
    F.Diagnostics.Errors=F.Diagnostics.Errors+1
    F.Diagnostics.LastError=tostring(area)..": "..tostring(err)
end
local v2Keys={"Name","Line","Box","Health","Distance","Skeleton","Counter"}
local v2Valid={Name=true,Line=true,Box=true,Health=true,Distance=true,Skeleton=true,Counter=true,HideBots=true}
F.Save=function()
    local rows={"return {",
        "  AimEnabled = "..tostring(S.AimEnabled)..",",
        "  AimSpeed = "..tostring(S.AimSpeed)..",",
        "  AimTarget = "..tostring(S.AimTarget)..",",
        "  WallEnabled = "..tostring(S.WallEnabled)..",",
        "  WallVisible = "..tostring(S.WallVisible)..",",
        "  WallOccluded = "..tostring(S.WallOccluded)..",",
        "  AimCircle = "..tostring(S.AimCircle)..",",
        "  AimFOVVisible = "..tostring(S.AimFOVVisible)..",",
        "  MagicEnabled = "..tostring(S.MagicEnabled)..",",
        "  MagicFOVVisible = "..tostring(S.MagicFOVVisible)..","}
    for _,key in ipairs(v2Keys) do
        rows[#rows+1]="  "..key.." = "..tostring(_G.g_vipserver_ESPOptions[key]==true).."," 
    end
    rows[#rows+1]="  HideBots = "..tostring(_G.g_vipserver_ESPOptions.HideBots==true)..","
    rows[#rows+1]="}"
    local payload=table.concat(rows,"\n")
    local paths=g_vipserver_ESPSettingsPaths()
    for _,path in ipairs(paths) do
        local ok=g_vipserver_ESPWriteSettings(path,payload)
        if ok then return true end
    end
    return false
end
F.MarkDirty=function(immediate)
    F.Dirty=true
    if immediate then if F.Save() then F.Dirty=false end end
end
F.Wake=function()
    F.AimDue=0
    if F.Magic then F.Magic.Due=0 end
    if F.CircleHUD then F.CircleHUD.Request() end
    if type(_G.g_vipserver_VIPShotESPForceRefresh)=="function" then
        _G.g_vipserver_VIPShotESPForceRefresh()
    end
end
F.ESPSettingsEventType=-14050701
F.ESPSettingsEventID=2
F.NotifyESPSettings=function()
    if EventSystem and type(EventSystem.postEvent)=="function" then
        F._syncingESPUI=true
        pcall(EventSystem.postEvent,EventSystem,F.ESPSettingsEventType,F.ESPSettingsEventID)
        F._syncingESPUI=false
    end
end
F.InstallNativeBulkSwitch=function(class)
    if type(class)~="table" or type(class.OnSelected)~="function" then return false end
    if class.__PremiumNativeBulkV7 then return true end
    local original=class.OnSelected
    class.OnSelected=function(self,index)
        local repeatBulk=false
        local data
        pcall(function()
            data=self.Data
            repeatBulk=data and data.LunarBulk and self.UIRoot.Selector:GetSelectedIndex()==index or false
        end)
        local result=original(self,index)
        if repeatBulk and data and type(data.SetFunc)=="function" then
            return data.SetFunc(data.Key,self:_IndexToValue(index))
        end
        return result
    end
    class.__PremiumNativeBulkV7=true
    return true
end
F.SetESP=function(version,key,value)
    local options,validKeys
    if version==2 then options,validKeys=_G.g_vipserver_ESPOptions,v2Valid
    else return false end
    if type(options)~="table" or not validKeys[key] then return false end
    local on=(value==true or value==1)
    if options[key]~=on then
        options[key]=on
        if key=="HideBots" then
            g_vipserver_ShotESP.LastScanClock=-999
            if F.Wall then F.Wall.LastTick=-999; F.Wall.LastCleanup=-999 end
            if type(_G.SaveModSettings)=="function" then pcall(_G.SaveModSettings) end
        end
        F.MarkDirty(true)
        F.Wake()
        F.NotifyESPSettings()
        if type(_G.SyncPremiumESPLogo)=="function" then pcall(_G.SyncPremiumESPLogo) end
    end
    return true
end
F.GetESPAll=function(version)
    local keys,options
    if version==2 then keys,options=v2Keys,_G.g_vipserver_ESPOptions
    else return false end
    if type(options)~="table" then return false end
    for _,key in ipairs(keys) do
        if options[key]~=true then return false end
    end
    return true
end
F.SetESPAll=function(version,value)
    local keys,options
    if version==2 then keys,options=v2Keys,_G.g_vipserver_ESPOptions
    else return false end
    if type(options)~="table" then return false end
    local on=(value==true or value==1)
    for _,key in ipairs(keys) do options[key]=on end
    F.MarkDirty(true)
    F.Wake()
    F.NotifyESPSettings()
    if type(_G.SyncPremiumESPLogo)=="function" then pcall(_G.SyncPremiumESPLogo) end
    return true
end
F.AimSettingsEventType=-14050701
F.AimSettingsEventID=1
F.NotifyAimSettings=function()
    if EventSystem and type(EventSystem.postEvent)=="function" then
        pcall(EventSystem.postEvent,EventSystem,F.AimSettingsEventType,F.AimSettingsEventID)
    end
end
F.SetAimMode=function(value)
    local mode=number(value,0,1,0)
    local changed=S.AimEnabled~=(mode==1)
    S.AimEnabled=mode==1
    _G.XthrlenConfig=_G.XthrlenConfig or {}
    _G.XthrlenConfig.AimTouchEnable=S.AimEnabled
    _G.XthrlenState=_G.XthrlenState or {}
    if not S.AimEnabled then
        _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0;F.AimLastClock=nil
    end
    if F.CircleHUD and type(F.CircleHUD.Request)=="function" then pcall(F.CircleHUD.Request) end
    F.MarkDirty(true)
    F.Wake()
    if changed then F.NotifyAimSettings() end
    return true
end
F.SetAim=function(value)
    local on=(value==true or value==1)
    return F.SetAimMode(on and 1 or 0)
end
F.SetAimSpeed=function(value)
    local previous=S.AimSpeed
    S.AimSpeed=number(value,1,200,100)
    if S.AimSpeed~=previous then
        F.AimLastClock=nil;F.AimDue=0
        _G.XthrlenState=_G.XthrlenState or {}
        _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0
    end
    if _G.XthrlenState and _G.XthrlenState.CustomTextData then
        _G.XthrlenState.CustomTextData.AimTouchHipSpeed=S.AimSpeed
        _G.XthrlenState.CustomTextData.AimTouchScopeSpeed=S.AimSpeed
    end
    F.MarkDirty()
    return true
end
F.SetAimTarget=function(value)
    S.AimTarget=number(value,1,3,1)
    F.MarkDirty(true)
    return true
end
F.SetWall=function(enabled)
    local on=(enabled==true or enabled==1)
    if S.WallEnabled==on then return true end
    S.WallEnabled=on
    if not on and F.Wall then F.Wall.Stop() end
    if F.Wall then F.Wall.Due=0 end
    F.MarkDirty(true)
    F.Wake()
    return true
end
F.SetWallColor=function(key,value)
    if key~="WallVisible" and key~="WallOccluded" then return false end
    local n=number(value,1,7,S[key])
    if S[key]==n then return true end
    S[key]=n
    if F.Wall then F.Wall.UpdateColors();F.Wall.Due=0 end
    F.MarkDirty(true)
    if S.WallEnabled then F.Wake() end
    return true
end
F.SetAimCircle=function(value)
    local n=number(value,120,240,120)
    if S.AimCircle==n then return true end
    S.AimCircle=n
    if F.CircleHUD then F.CircleHUD.Request() end
    F.MarkDirty()
    F.Wake()
    return true
end
F.SetAimFOVVisible=function(value)
    local on=(value==true or value==1)
    if S.AimFOVVisible==on then return true end
    S.AimFOVVisible=on
    if F.CircleHUD then F.CircleHUD.Request() end
    F.MarkDirty(true)
    F.Wake()
    return true
end
F.SetMagicFOVVisible=function(value)
    local on=(value==true or value==1)
    if S.MagicFOVVisible==on then return true end
    S.MagicFOVVisible=on
    if F.CircleHUD then F.CircleHUD.Request() end
    F.MarkDirty(true)
    if S.MagicEnabled then F.Wake() end
    return true
end
F.SetMagicScale=function(value)
    local n=number(value,50,200,100)
    if S.MagicScale==n then return true end
    S.MagicScale=n
    if F.Magic then pcall(F.Magic.Stop); F.Magic.Due=0 end
    F.MarkDirty(true)
    if S.MagicEnabled then F.Wake() end
    return true
end
F.SetMagic=function(value)
    local on=(value==true or value==1)
    if S.MagicEnabled==on then return true end
    S.MagicEnabled=on
    if not on and F.Magic then pcall(F.Magic.Stop) end
    if F.Magic then F.Magic.Due=0 end
    if F.CircleHUD then F.CircleHUD.Request() end
    F.MarkDirty(true)
    F.Wake()
    return true
end

-- One retained aim circle, shared by both aim modes and magic bullet.
-- The existing feature runner performs bounded construction; no new timer.
do
    local F=_G.LunarFeatures
    local Layout,anchorClass,tools
    pcall(function() Layout=import("WidgetLayoutLibrary") end)
    pcall(function() anchorClass=import("Anchors") end)
    pcall(function() tools=require("GameLua.Mod.BaseMod.Common.UI.InGameUITools") end)
    local function valid(v) return v and g_vipserver_ESPValid(v) end
    local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
    function F.CircleDiameter(key)
        local v3 = _G.Aye641AimV3 and _G.Aye641AimV3.Settings
        local v3Active = v3 and (v3.AimEnabled or v3.AimShotgun or v3.AimSniperScope)
        if key ~= "magic" and v3Active then
            local fovVal = tonumber(v3.AimFOV)
            if finite(fovVal) and fovVal > 0 then
                local vpX, vpScale = 1920, 1
                pcall(function()
                    local ui = require("client.common.ui_util")
                    if ui and ui.GetViewportSize then
                        local sz = ui.GetViewportSize()
                        if sz and finite(sz.X) and sz.X > 100 then vpX = sz.X end
                    end
                    if Layout and Layout.GetViewportScale and F.PC then
                        local sc = Layout.GetViewportScale(F.PC())
                        if finite(sc) and sc > 0 then vpScale = sc end
                    end
                end)
                local diam = (fovVal / 100.0) * (vpX / vpScale)
                return math.max(20, math.min((vpX / vpScale) * 1.5, diam))
            end
        end
        local n=tonumber(F.Settings.AimCircle)
        if not finite(n) then n=120 end
        return math.max(120,math.min(240,n))
    end
    function F.CircleRadiusPixels(pc, _key)
        local scale=1
        pcall(function()
            local n=Layout and Layout.GetViewportScale and Layout.GetViewportScale(pc)
            if finite(n) and n>0 then scale=n end
        end)
        return F.CircleDiameter(_key)*.5*scale
    end
    local C={Due=0,Rings={},Status="idle"}
    F.CircleHUD=C
    local specs={{Key="aim",Color={1,1,1,.93}},{Key="magic",Color={1,0.35,0.9,0.85}}}
    local function remove(r)
        if r and r.Widget then pcall(function()r.Widget:RemoveFromParent()end) end
    end
    function C.Stop()
        for _,r in pairs(C.Rings) do remove(r) end
        C.Rings={};C.Parent=nil;C.Due=0;C.Status="idle";C.Failures=0;C.Blocked=false
    end
    local function parent()
        if not tools then pcall(function()tools=require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")end) end
        if not tools then return end
        local ok,root=pcall(tools.GetMainControlBaseUI)
        if ok and valid(root) then
            local p=root.CanvasPanel_0 or root.CanvasPanel_42
            if valid(p) then return p end
        end
        local okCanvas,p=pcall(g_vipserver_ESPGetCanvas)
        if okCanvas and valid(p) then return p end
    end
    local function create(spec,p)
        local r={Count=0,Key=spec.Key,Visible=false}
        C.Rings[spec.Key]=r -- own the partial widget before any native call can fail
        r.Widget=CGame:NewObjectFromPath("/Script/UMG.CanvasPanel",p)
        assert(valid(r.Widget),"circle container unavailable")
        r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        r.Slot=p:AddChildToCanvas(r.Widget)
        local ok,a=pcall(function()return Anchors()end)
        if not ok or not a then ok,a=pcall(function()return anchorClass()end)end
        if not ok or not a then ok,a=pcall(function()return r.Slot:GetAnchors()end)end
        assert(ok and a,"circle anchors unavailable")
        a.Minimum=g_vipserver_ESPV2(.5,.5);a.Maximum=g_vipserver_ESPV2(.5,.5)
        r.Slot:SetAnchors(a);r.Slot:SetAlignment(g_vipserver_ESPV2(.5,.5))
        r.Slot:SetPosition(g_vipserver_ESPV2(0,0));r.Slot:SetAutoSize(false)
        r.Slot:SetSize(g_vipserver_ESPV2(120,120));r.Slot:SetZOrder(65)
        r.Widget:SetRenderTransformPivot(g_vipserver_ESPV2(.5,.5))
        return r
    end
    local function piece(r,spec)
        local i=r.Count
        local sweep=1
        local a=i*math.pi*2/40;local b=(i+sweep)*math.pi*2/40
        local x,y=math.cos(a),math.sin(a)
        local dx,dy=math.cos(b)-x,math.sin(b)-y
        local line=CGame:NewObjectFromPath("/Script/UMG.Border",r.Widget)
        assert(valid(line),"circle segment unavailable")
        local slot=r.Widget:AddChildToCanvas(line)
        line:SetBrushColor(LinearColor(spec.Color[1],spec.Color[2],spec.Color[3],spec.Color[4]))
        line:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        line:SetRenderTransformPivot(g_vipserver_ESPV2(0,.5))
        line:SetRenderAngle((a+(b-a)*.5+math.pi*.5)*180/math.pi)
        slot:SetAutoSize(false);slot:SetPosition(g_vipserver_ESPV2(60+60*x,60+60*y-.75))
        slot:SetSize(g_vipserver_ESPV2(60*math.sqrt(dx*dx+dy*dy)+.25,1.5))
        r.Count=i+1
    end
    function C.Request() C.Due=0;C.Blocked=false;C.Failures=0 end
    function C.NextInterval(now)
        if C.Blocked then return .5 end
        return math.max(.001,(C.Due or now+.5)-now)
    end
    function C.Tick(now)
        now=now or F.Now()
        if C.Last and now<C.Last then C.Due=0 end
        C.Last=now
        if C.Blocked or (C.Due and now<C.Due) then return end
        C.Due=now+.5
        -- Visibility never changes the shared radius or either targeting feature.
        local v3s = _G.Aye641AimV3 and _G.Aye641AimV3.Settings
        local v3On = v3s and (v3s.AimEnabled or v3s.AimShotgun or v3s.AimSniperScope)
        local wanted={
            aim=((F.Settings.AimEnabled or v3On) and F.Settings.AimFOVVisible~=false),
            magic=(F.Settings.MagicEnabled==true and F.Settings.MagicFOVVisible~=false)
        }
        if not wanted.aim then
            for _,r in pairs(C.Rings)do
                if r.Visible then pcall(function()r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end);r.Visible=false end
            end
            C.Status="idle";return
        end
        local p=parent()
        if not p then C.Status="waiting_ui";return end
        if C.Parent~=p then C.Stop();C.Parent=p;C.Due=now+.5 end
        local budget=8
        local ok,err=pcall(function()
            for _,spec in ipairs(specs)do
                local r=C.Rings[spec.Key]
                if r and not valid(r.Widget) then remove(r);C.Rings[spec.Key]=nil;r=nil end
                if wanted[spec.Key] then
                    if not r then r=create(spec,p) end
                    while r.Count<40 and budget>0 do piece(r,spec);budget=budget-1 end
                    if r.Count<40 then C.Due=now+1/60;C.Status="building"
                    else
                        local diameter=F.CircleDiameter(spec.Key)
                        if r.Diameter~=diameter then
                            r.Widget:SetRenderScale(g_vipserver_ESPV2(diameter/120,diameter/120));r.Diameter=diameter
                        end
                        if not r.Visible then r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible);r.Visible=true end
                        C.Status="ready"
                    end
                elseif r and r.Visible then r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed);r.Visible=false end
            end
        end)
        if not ok then
            local failures=(C.Failures or 0)+1
            C.Stop();C.Parent=p;C.Failures=failures;C.Blocked=failures>=3;C.Due=now+failures
            C.Status="ui_error";F.Error("CircleHUD",err)
        end
    end
end

-- Per-mesh physics refresh candidate. Shared aggregate data is restored before
-- each transaction returns. No yield, coroutine or timer occurs in a transaction.
-- Actual native per-instance collision behavior must be verified in the game.
do
    local F=_G.LunarFeatures
    local pendingGeometry=_G.__LunarMagicRestorePending or {}
    local pendingInstances=_G.__LunarMagicInstancePending or {}
    _G.__LunarMagicRestorePending=pendingGeometry
    _G.__LunarMagicInstancePending=pendingInstances
    for _,r in pairs(pendingGeometry)do
        r.RetryAt=nil
        if r.Meshes and not r.Transaction then r.Legacy=true end
    end
    for _,r in pairs(pendingInstances)do r.Restoring=true;r.RetryAt=nil end
    local B={Due=0,Records=pendingInstances,Geometry=pendingGeometry,
        Rejected=setmetatable({},{__mode="k"}),Diagnostics={Applied=0,RefreshRequests=0,
            Restored=0,GeometryFailures=0,RestoreFailures=0,SkippedUnsupported=0,
            SetPhysicsAssetCalls=0,LastSkipReason=nil}}
    F.Magic=B
    local function snapshot()
        return {Pawns=0,Valid=0,TeamKnown=0,Enemy=0,Alive=0,Asset=0,Projected=0,
            Inside=0,Shared=0,Shapes=0,WriteAccepted=0,RefreshCalled=0,RefreshMissing=0,
            Applied=0,Pending=0,Rejected=0,NoAsset=0}
    end
    B.Diagnostics.Snapshot=snapshot()
    function B.GetDiagnosticText()
        if not F.Settings.MagicEnabled and not next(B.Records) and not next(B.Geometry) then return "" end
        return "MAGIC "..tostring(B.Status or "inactive").."\n"..tostring(B.Diagnostics.LastSkipReason or "instance behavior unverified")
    end

    local function valid(v)return v and g_vipserver_ESPValid(v)end
    local function finite(v)return type(v)=="number" and v==v and math.abs(v)<math.huge end
    local function get(o,k)
        if not o then return end
        local ok,v=pcall(function()return o[k]end);if ok then return v end
    end
    local function call(o,k,...)
        local fn=get(o,k)
        if type(fn)~="function" then return end
        local ok,value=pcall(fn,o,...)
        if ok then return value end
    end
    -- SLua may return a native array userdata, not a Lua table. Collect a
    -- complete snapshot before changing any asset; discard partial traversals.
    local function collectPawns(pawns)
        if pawns==nil then return end
        local ok,list,count=pcall(function()
            local values,n={},0
            for _,actor in pairs(pawns) do
                n=n+1;assert(n<=4096,"pawn snapshot exceeds bound")
                values[n]=actor
            end
            return values,n
        end)
        local num,getAt=get(pawns,"Num"),get(pawns,"Get")
        if type(num)=="function" and type(getAt)=="function" then
            local sizeOK,size=pcall(num,pawns)
            if not sizeOK or not finite(size) or size<0 or size%1~=0 or size>4096 then return end
            if ok and count==size then return list end
            local nativeOK,native=pcall(function()
                local values={}
                for i=0,size-1 do
                    local actor=getAt(pawns,i)
                    assert(actor~=nil,"incomplete native pawn snapshot")
                    values[i+1]=actor
                end
                return values
            end)
            if nativeOK then return native end
            return
        end
        if ok then return list end
    end
    local function element(a,i)
        if not a then return end
        local ok,value=pcall(function()
            if type(get(a,"Get"))=="function" then return a:Get(i) end
            return a[i+1]
        end)
        if ok then return value end
    end
    local function asset(mesh)
        if not valid(mesh) then return end
        local a=get(mesh,"PhysicsAssetOverride")
        if not valid(a) then a=get(get(mesh,"SkeletalMesh"),"PhysicsAsset") end
        if valid(a) and get(a,"SkeletalBodySetups") then return a end
    end
    local function write(record,values)
        local bs=record.Body;local ag=get(bs,"AggGeom")
        local array=(ag and get(ag,record.Kind)) or get(bs,record.Kind)
        assert(array,"physics shape array disappeared")
        local shape=element(array,0);assert(shape,"physics shape disappeared")
        for key,value in pairs(values)do shape[key]=value end
        if type(get(array,"Set"))=="function" then assert(array:Set(0,shape)~=false,"shape write rejected") else array[1]=shape end
        if ag then
            -- Struct fields can be copy-bound in SLua: commit the array into
            -- its aggregate before committing the aggregate into BodySetup.
            ag[record.Kind]=array
            bs.AggGeom=ag
        else bs[record.Kind]=array end
        local latestAg=get(bs,"AggGeom")
        local latestArray=(latestAg and get(latestAg,record.Kind))or get(bs,record.Kind)
        local latest=element(latestArray,0)
        for key,value in pairs(values)do
            local actual=get(latest,key)
            assert(finite(actual) and math.abs(actual-value)<=math.max(1,math.abs(value))*1e-5,"physics extent write not accepted")
        end
    end
    -- Head-prioritized hitbox parameters: head > torso > shrunken limbs (prevents limb hits on body/head aim)
    local zaletikTargets={
        head={Kind="SphereElems",Values={Radius=46.0}},
        neck_01={Kind="SphereElems",Values={Radius=22.0}},
        pelvis={Kind="BoxElems",Values={X=36.0,Y=42.0,Z=30.0}},
        spine_01={Kind="BoxElems",Values={X=28.0,Y=36.0,Z=26.0}},
        spine_02={Kind="BoxElems",Values={X=30.0,Y=38.0,Z=28.0}},
        spine_03={Kind="BoxElems",Values={X=36.0,Y=44.0,Z=32.0}},
        upperarm_l={Kind="SphylElems",Values={Radius=12.0,Length=28.0}},
        upperarm_r={Kind="SphylElems",Values={Radius=12.0,Length=28.0}},
        lowerarm_l={Kind="SphylElems",Values={Radius=10.0,Length=22.0}},
        lowerarm_r={Kind="SphylElems",Values={Radius=10.0,Length=22.0}},
        hand_l={Kind="SphereElems",Values={Radius=8.0}},
        hand_r={Kind="SphereElems",Values={Radius=8.0}},
        thigh_l={Kind="SphylElems",Values={Radius=14.0,Length=30.0}},
        thigh_r={Kind="SphylElems",Values={Radius=14.0,Length=30.0}},
        calf_l={Kind="SphylElems",Values={Radius=12.0,Length=26.0}},
        calf_r={Kind="SphylElems",Values={Radius=12.0,Length=26.0}},
        foot_l={Kind="SphylElems",Values={Radius=8.0,Length=18.0}},
        foot_r={Kind="SphylElems",Values={Radius=8.0,Length=18.0}}
    }
    local shapes={{"BoxElems",{"X","Y","Z"}},{"SphylElems",{"Radius","Length"}},{"SphereElems",{"Radius"}}}
    local function readOverride(mesh)
        return pcall(function()return mesh.PhysicsAssetOverride end)
    end
    local function hasRefresh(mesh)
        return type(get(mesh,"RecreatePhysicsState"))=="function"
            or type(get(mesh,"SetPhysicsAsset"))=="function"
    end
    local function matches(mesh,r)
        local ok,override=readOverride(mesh)
        return ok and override==r.Override and asset(mesh)==r.Asset
    end
    local function repairChoice(mesh,r)
        if matches(mesh,r) then r.RepairSelection=nil;return true end
        if not r.RepairSelection then return false end
        local ok=pcall(function()mesh.PhysicsAssetOverride=r.Override end)
        if ok and matches(mesh,r) then r.RepairSelection=nil;return true end
        return false
    end
    local function refresh(mesh,r)
        if not valid(mesh) then return false,"invalid_mesh" end
        if not matches(mesh,r) and not repairChoice(mesh,r) then return false,"asset_selection_changed" end
        local function attempt(method,setAsset)
            B.Diagnostics.RefreshRequests=B.Diagnostics.RefreshRequests+1
            B.Refreshing=true
            local ok,result
            if setAsset then
                B.Diagnostics.SetPhysicsAssetCalls=B.Diagnostics.SetPhysicsAssetCalls+1
                ok,result=pcall(method,mesh,r.Override,true)
            else ok,result=pcall(method,mesh) end
            B.Refreshing=false
            if not matches(mesh,r) then
                r.RepairSelection=true
                repairChoice(mesh,r)
                return false,"refresh_changed_asset_selection",true
            end
            if not ok or result==false then return false,"native_refresh_failed: "..tostring(result),false end
            return true
        end
        local method=get(mesh,"RecreatePhysicsState")
        local firstError
        if type(method)=="function" then
            local ok,why,selectionChanged=attempt(method,false)
            if ok or selectionChanged then return ok,why end
            firstError=why
        end
        method=get(mesh,"SetPhysicsAsset")
        if type(method)=="function" then return attempt(method,true) end
        return false,firstError or "refresh_api_unavailable"
    end
    local function makePlan(a)
        local mScale=math.max(0.5,math.min(2.0,(tonumber(F.Settings.MagicScale) or 100)/100.0))
        local changes={}
        local setups=a.SkeletalBodySetups
        for i=0,79 do
            local body=element(setups,i)
            if not body or not valid(body) then break end
            local name=tostring(get(body,"BoneName") or ""):lower()
            local target=zaletikTargets[name]
            if not target then
                for pattern,t in pairs(zaletikTargets)do if name:find(pattern,1,true)then target=t;break end end
            end
            if target then
                local ag=get(body,"AggGeom")
                local exactArray=(ag and get(ag,target.Kind)) or get(body,target.Kind)
                local exactShape=element(exactArray,0)
                if exactShape then
                    local c={Body=body,Kind=target.Kind,Original={},Scaled={}}
                    local count,missing=0,false
                    for key,tVal in pairs(target.Values)do
                        local value=get(exactShape,key)
                        if finite(value) and value>=0 then
                            c.Original[key]=value;c.Scaled[key]=tVal*mScale;count=count+1
                        else missing=true end
                    end
                    if count>0 and (target.Kind~="BoxElems" or not missing) then changes[#changes+1]=c end
                else
                    for _,spec in ipairs(shapes)do
                        local array=(ag and get(ag,spec[1])) or get(body,spec[1])
                        local shape=element(array,0)
                        if shape then
                            local c={Body=body,Kind=spec[1],Original={},Scaled={}}
                            local count,missing=0,false
                            for _,key in ipairs(spec[2])do
                                local value=get(shape,key)
                                if finite(value) and value>=0 then
                                    local tVal=target.Values[key] or target.Values.Radius or target.Values.Z or value
                                    c.Original[key]=value;c.Scaled[key]=tVal*mScale;count=count+1
                                else missing=true end
                            end
                            if count>0 and (spec[1]~="BoxElems" or not missing) then changes[#changes+1]=c end
                        end
                    end
                end
            end
        end
        assert(#changes>0,"no_supported_physics_shapes")
        return changes
    end
    local function restoreGeometry(a,g,now,force)
        if g.InFlight and not force then return false end
        if not valid(a) then B.Geometry[a]=nil;return true end
        if not force and g.RetryAt and now<g.RetryAt then return false end
        g.RetryAt=now+.5
        local all=true
        for _,change in ipairs(g.Changes or {})do
            if not change.Restored then
                if not valid(change.Body) then change.Restored=true
                else
                    local ok,why=pcall(write,change,change.Original)
                    if ok then change.Restored=true
                    else all=false;B.Diagnostics.LastSkipReason="geometry_restore_failed: "..tostring(why) end
                end
            end
        end
        -- Old R3 journals could have left several native meshes instantiated
        -- from scaled shared data. Restore those only after all data is original.
        if all and g.Legacy then
            for mesh in pairs(g.Meshes or {})do
                if valid(mesh) and asset(mesh)==a then
                    local ok,override=readOverride(mesh)
                    local done=ok and refresh(mesh,{Asset=a,Override=override})
                    if not done then all=false else g.Meshes[mesh]=nil end
                else g.Meshes[mesh]=nil end
            end
        end
        if all then B.Geometry[a]=nil
        else B.Diagnostics.GeometryFailures=B.Diagnostics.GeometryFailures+1 end
        return all
    end
    local function pumpGeometry(now,force)
        for a,g in pairs(B.Geometry)do restoreGeometry(a,g,now,force) end
    end
    local function restoreInstance(mesh,r,now,force)
        r.Restoring=true
        if not valid(mesh) then B.Records[mesh]=nil;return true end
        if B.Geometry[r.Asset] then return false end
        if not force and r.RetryAt and now<r.RetryAt then return false end
        r.RetryAt=now+.5
        if not matches(mesh,r) then
            if r.RepairSelection then
                if not repairChoice(mesh,r) then B.Diagnostics.LastSkipReason="override_restore_pending";return false end
            else
                -- The game replaced the asset or mesh's override. Do not write
                -- the retired asset into the new selection or refresh it as old.
                B.Records[mesh]=nil
                return true
            end
        end
        local ok,why=refresh(mesh,r)
        if ok then
            B.Records[mesh]=nil;B.Diagnostics.Restored=B.Diagnostics.Restored+1
            return true
        end
        B.Diagnostics.RestoreFailures=B.Diagnostics.RestoreFailures+1
        B.Diagnostics.LastSkipReason=why
        return false
    end
    local function reject(mesh,why,now)
        local previous=B.Rejected[mesh]
        B.Rejected[mesh]={Reason=tostring(why),Attempts=(previous and previous.Attempts or 0)+1,RetryAt=now+2}
        B.Diagnostics.LastSkipReason=tostring(why)
        B.Diagnostics.SkippedUnsupported=B.Diagnostics.SkippedUnsupported+1
    end
    local function applyInstance(actor,mesh,a,now,stats)
        if B.InTransaction or not F.Settings.MagicEnabled or (F.Token and F.Token.Stopped) then return false end
        if B.Geometry[a] then return false end
        if not hasRefresh(mesh) then reject(mesh,"refresh_api_unavailable",now);return false end
        local overrideOK,override=readOverride(mesh)
        if not overrideOK then reject(mesh,"override_unreadable",now);return false end
        local planned,changes=pcall(makePlan,a)
        if not planned then reject(mesh,changes,now);return false end
        local g={Changes=changes,Transaction=true}
        B.Geometry[a]=g -- original values journaled before the first mutation
        B.InTransaction=true;g.InFlight=true
        local r={Actor=actor,Mesh=mesh,Asset=a,Override=override,Restoring=false,Applied=false}
        local didRefresh,refreshOK,refreshWhy=false,false,nil
        local written,writeWhy=pcall(function()
            for _,change in ipairs(changes)do
                stats.Shapes=stats.Shapes+1
                write(change,change.Scaled);stats.WriteAccepted=stats.WriteAccepted+1
            end
            B.Records[mesh]=r -- own any partially changed native state before calling it
            didRefresh=true
            refreshOK,refreshWhy=refresh(mesh,r)
        end)
        -- Always restore aggregate data, even if any write or refresh threw.
        -- Deliberately do not refresh a successfully instantiated target here.
        g.InFlight=nil
        local restoreCallOK,geometryOK=pcall(restoreGeometry,a,g,now,true)
        if not restoreCallOK then
            geometryOK=false;B.Diagnostics.LastSkipReason="geometry_restore_exception"
        end
        B.InTransaction=false
        if B.StopRequested or not F.Settings.MagicEnabled then
            B.StopRequested=nil
            B.Stop()
            return false
        end
        if written and refreshOK and geometryOK then
            r.Applied=true;B.Rejected[mesh]=nil
            B.Diagnostics.Applied=B.Diagnostics.Applied+1;stats.RefreshCalled=stats.RefreshCalled+1
            return true
        end
        if didRefresh then
            r.Restoring=true
            if geometryOK then restoreInstance(mesh,r,now,true) end
        end
        reject(mesh,not written and writeWhy or (not geometryOK and "geometry_restore_pending" or refreshWhy),now)
        return false
    end
    function B.Stop()
        B.StopSerial=(B.StopSerial or 0)+1
        if B.InTransaction or B.Refreshing or B.Stopping then B.StopRequested=true;return end
        B.Stopping=true
        local now=F.Now()
        pumpGeometry(now,false)
        for mesh,r in pairs(B.Records)do restoreInstance(mesh,r,now,false) end
        B.Stopping=false;B.StopRequested=nil
        B.World=nil;B.Player=nil;B.Due=0;B.Rejected=setmetatable({},{__mode="k"})
        B.Status=(next(B.Records) or next(B.Geometry)) and "restore_pending" or "inactive"
    end
    function B.NextInterval(now)
        if not F.Settings.MagicEnabled and not next(B.Records) and not next(B.Geometry) then return .5 end
        return math.max(.001,(B.Due or now)-now)
    end

    local function point(c,frame)
        local aim1=F.Settings.AimEnabled and not F.Settings.Aim2Enabled
        local target=F.Settings.AimTarget
        local bone=aim1 and (target==2 and "spine_03" or (target==3 and "calf_l" or "head")) or "pelvis"
        local function usable(p)
            local x,y,z=ESPShared.VectorValues(p)
            if x and (x~=0 or y~=0 or z~=0) then return p end
        end
        local p=usable(call(c,"GetBonePos",bone,g_vipserver_ESPV3(0,0,0)))
            or usable(call(c,"GetSocketLocation",bone))
            or usable(call(get(c,"Mesh"),"GetSocketLocation",bone))
        if p then return p end
        p=usable(frame.Location) or usable(call(c,"K2_GetActorLocation"))
        if not p then return end
        local x,y,z=ESPShared.VectorValues(p)
        -- Match Aim1's existing location fallback; never modify cached/native vectors.
        if aim1 then z=z+(target==2 and 40 or (target==3 and -60 or 70)) end
        return g_vipserver_ESPV3(x,y,z)
    end
    local function currentLife(c)
        if not valid(c) then return end
        local frame=ESPShared.GetFrameRecord(c)
        if not frame.Alive or frame.LifeState=="knocked" or not ESPShared.Events.Counted(c) then return end
        if ESPShared.Events.Visible and not ESPShared.Events.Visible(c,frame) then return end
        return frame
    end
    -- Return the furthest confirmed selection stage. One callback samples each
    -- actor's bone/projection once; discovery reuses that same observation.
    local function bonePoint(c,frame,boneName)
        local p=call(c,"GetBonePos",boneName,g_vipserver_ESPV3(0,0,0))
            or call(c,"GetSocketLocation",boneName)
            or call(get(c,"Mesh"),"GetSocketLocation",boneName)
        local x,y,z=ESPShared.VectorValues(p)
        if x and (x~=0 or y~=0 or z~=0) then return p end
        if boneName=="head" then
            local base=frame.Location or call(c,"K2_GetActorLocation")
            local bx,by,bz=ESPShared.VectorValues(base)
            if bx then return g_vipserver_ESPV3(bx,by,bz+70) end
        end
    end
    local function selectionStage(c,player,pc,w,h,radius)
        if c==player or not valid(c) then return 0 end
        local mine=g_vipserver_ESPGetTeamID(player);local theirs=g_vipserver_ESPGetTeamID(c)
        if mine==nil or theirs==nil then return 0 end
        if tostring(mine)==tostring(theirs)then return 1 end
        local frame=currentLife(c)
        if not frame then return 2 end
        local anyProjected=false
        local r2=radius^2
        for _,boneName in ipairs({"head","spine_03","pelvis"}) do
            local bp=bonePoint(c,frame,boneName)
            if bp then
                local out=g_vipserver_ESPV2(0,0)
                local ok,yes,returned=pcall(function()return pc:ProjectWorldLocationToScreen(bp,out,false)end)
                if returned and finite(get(returned,"X")) and finite(get(returned,"Y")) then out=returned end
                if ok and (yes==true or yes==1) and finite(out.X) and finite(out.Y)
                    and out.X>=0 and out.Y>=0 and out.X<=w and out.Y<=h then
                    anyProjected=true
                    if (out.X-w*.5)^2+(out.Y-h*.5)^2<=r2 then return 5 end
                end
            end
        end
        if anyProjected then return 4 end
        local p=point(c,frame)
        local x=ESPShared.VectorValues(p)
        if not x then return 3 end
        local out=g_vipserver_ESPV2(0,0)
        local ok,yes,returned=pcall(function()return pc:ProjectWorldLocationToScreen(p,out,false)end)
        if returned and finite(get(returned,"X")) and finite(get(returned,"Y")) then out=returned end
        if not ok or (yes~=true and yes~=1) or not finite(out.X) or not finite(out.Y)
            or out.X<0 or out.Y<0 or out.X>w or out.Y>h then return 3 end
        return (out.X-w*.5)^2+(out.Y-h*.5)^2<=r2 and 5 or 4
    end
    function B.Tick(now)
        if B.InTransaction or B.Refreshing or B.Stopping then return end
        if F.Token and F.Token.Stopped then B.Stop();return end
        local passSerial=B.StopSerial or 0
        now=now or F.Now()
        if B.Last and now<B.Last then
            B.Due=0
            for _,g in pairs(B.Geometry)do g.RetryAt=nil end
            for _,r in pairs(B.Records)do r.RetryAt=nil end
            for _,r in pairs(B.Rejected)do r.RetryAt=now end
        end
        B.Last=now
        pumpGeometry(now,false)
        if B.StopRequested then B.Stop();return end
        local pc=g_vipserver_ESPGetController();local player=g_vipserver_ESPGetLocalCharacter()
        local world=g_vipserver_ESPWorld()
        local contextOK=F.Settings.MagicEnabled and valid(pc) and valid(player) and world~=nil
        local w,h,radius
        if contextOK then
            w,h=g_vipserver_ESPViewport(pc)
            contextOK=finite(w) and finite(h) and w>0 and h>0
            if contextOK then
                radius=F.CircleRadiusPixels(pc,"aim")
                local isADS=false
                pcall(function()
                    isADS=(player.bIsGunADS==true) or (player.bIsWeaponAiming==true) or (player.bIsScope==true)
                end)
                if isADS then
                    radius=math.max(radius*2.5, math.min(w,h)*0.42)
                end
            end
        end
        local samples,retained={},{}
        local localMesh=get(player,"Mesh")
        local function selectedOnce(c,stats)
            local stage=samples[c]
            if stage==nil then stage=selectionStage(c,player,pc,w,h,radius);samples[c]=stage end
            if stats then
                if stage>=1 then stats.TeamKnown=stats.TeamKnown+1 end
                if stage>=2 then stats.Enemy=stats.Enemy+1 end
                if stage>=3 then stats.Alive=stats.Alive+1 end
                if stage>=4 then stats.Projected=stats.Projected+1 end
                if stage==5 then stats.Inside=stats.Inside+1 end
            end
            -- Lifecycle delegates can run during native calls. Cached screen
            -- coordinates never override a current knock/death notification.
            return stage==5 and currentLife(c)~=nil
        end
        for mesh,r in pairs(B.Records)do
            local keep=contextOK and B.World==world and B.Player==player and not r.Restoring
                and mesh~=localMesh and get(r.Actor,"Mesh")==mesh and matches(mesh,r)
                and selectedOnce(r.Actor)
            if keep then retained[mesh]=true else restoreInstance(mesh,r,now,false) end
        end
        if B.StopRequested then B.Stop();return end
        if now<(B.Due or 0) then return end
        B.Due=now+.10
        if not F.Settings.MagicEnabled then
            B.Status=(next(B.Records) or next(B.Geometry)) and "restore_pending" or "inactive"
            B.Due=now+.5;return
        end
        if not contextOK then B.Status="waiting_context";B.Due=now+.5;return end
        if B.World~=world or B.Player~=player then B.World=world;B.Player=player end
        local stats=snapshot();B.Diagnostics.Snapshot=stats;B.Diagnostics.LastSkipReason=nil
        local pawns=collectPawns(ESPShared.GetFramePawns())
        if not pawns then
            B.Status="pawn_snapshot_unavailable";B.Diagnostics.LastSkipReason=B.Status;B.Due=now+.5
            return
        end
        local budget=2
        local seen,groups={},{}
        for _,actor in ipairs(pawns)do
            stats.Pawns=stats.Pawns+1
            if valid(actor) then
                stats.Valid=stats.Valid+1
                local qualifies=selectedOnce(actor,stats)
                local mesh=get(actor,"Mesh")
                if valid(mesh) then
                    local group=groups[mesh]
                    if not group then group={};groups[mesh]=group end
                    if qualifies then group.Actor=group.Actor or actor else group.Blocked=true end
                end
                if qualifies then
                    if asset(mesh) then
                        stats.Asset=stats.Asset+1
                    else stats.NoAsset=stats.NoAsset+1 end
                end
            end
        end
        if groups[localMesh] then groups[localMesh].Blocked=true end
        for mesh,group in pairs(groups)do
            if (B.StopSerial or 0)~=passSerial or (F.Token and F.Token.Stopped) then break end
            local actor=group.Actor
            if group.Blocked then
                retained[mesh]=nil
                local active=B.Records[mesh]
                if active then restoreInstance(mesh,active,now,false) end
            end
            if actor and not group.Blocked then
                local a=asset(mesh)
                if a then
                    seen[mesh]=true
                    local current=B.Records[mesh]
                    if current and current.Actor~=actor then restoreInstance(mesh,current,now,true) end
                    local rejection=B.Rejected[mesh]
                    if rejection then
                        stats.Rejected=stats.Rejected+1;B.Diagnostics.LastSkipReason=rejection.Reason
                    end
                    if budget>0 and not B.Records[mesh] and not B.Geometry[a]
                        and (not rejection or (rejection.Attempts<3 and now>=rejection.RetryAt)) then
                        if currentLife(actor) then budget=budget-1;applyInstance(actor,mesh,a,now,stats) end
                    end
                end
            elseif actor and group.Blocked then
                B.Diagnostics.LastSkipReason="shared_mesh_component"
            end
            if not F.Settings.MagicEnabled or (B.StopSerial or 0)~=passSerial then break end
        end
        -- A registry omission alone cannot undo this callback's direct live,
        -- in-circle observation. Invalid/dead/outside actors and shared component
        -- aliases still restore; lifecycle changes during apply are rechecked.
        for mesh,r in pairs(B.Records)do
            if (not seen[mesh] and not retained[mesh]) or not currentLife(r.Actor) then
                restoreInstance(mesh,r,now,false)
            end
        end
        local applied,pendingCount=0,0
        for _,r in pairs(B.Records)do
            if r.Restoring then pendingCount=pendingCount+1 else applied=applied+1 end
        end
        for _ in pairs(B.Geometry)do pendingCount=pendingCount+1 end
        stats.Applied=applied;stats.Pending=pendingCount
        if pendingCount>0 then B.Status="restore_pending"
        elseif applied>0 then B.Status="instance_refresh_called"
        elseif B.Diagnostics.LastSkipReason then B.Status="skipped"
        else B.Status="waiting_target" end
    end

end

-- The transplanted ESP1 renderer is removed. Preserve the Wall scheduler
-- from the original combined V5 script without adding extra timers.
F.Pump=function(now)
    local authorized=_G.LicenseValid==true
    if not authorized then
        if F.Wall and F.Wall.Stop and S.WallEnabled then pcall(F.Wall.Stop) end
        if _G.XthrlenConfig then _G.XthrlenConfig.AimTouchEnable=false end
        F.AimLastClock=nil
        if F.Magic then pcall(F.Magic.Stop) end
        if F.CircleHUD then pcall(F.CircleHUD.Stop) end
        return
    end
    _G.XthrlenConfig=_G.XthrlenConfig or {}
    _G.XthrlenConfig.AimTouchEnable=S.AimEnabled
    local pc=g_vipserver_ESPGetController()
    local pawn=g_vipserver_ESPGetLocalCharacter()
    local world=g_vipserver_ESPWorld()
    if world~=F.LastWorld or pc~=F.LastPC or pawn~=F.LastPawn then
        _G.XthrlenState=_G.XthrlenState or {}
        _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0
        F.AimLastClock=nil;F.AimDue=0
        if F.Magic then pcall(F.Magic.Stop) end
        if F.CircleHUD then pcall(F.CircleHUD.Stop) end
        if F.Wall then
            if world~=F.LastWorld then
                F.Wall.ConsoleWorld=nil
                F.Wall.LastCvarTime=nil
                F.Wall.WasFighting=false
                F.Wall.ColorGen=(F.Wall.ColorGen or 0)+1
                F.Wall.CompAt=setmetatable({},{__mode="k"})
                F.Wall.Meshes={};F.Wall.Pawns={}
            end
            F.Wall.LastTick=-999;F.Wall.LastCleanup=-999;F.Wall.Due=0
        end
        F.LastWorld,F.LastPC,F.LastPawn=world,pc,pawn
    end
    if not g_vipserver_ESPValid(pc) or not g_vipserver_ESPValid(pawn) then
        if F.Magic then pcall(F.Magic.Stop) end
        if F.CircleHUD then pcall(F.CircleHUD.Stop) end
    else
        if F.CircleHUD then
            local ok,err=pcall(F.CircleHUD.Tick,now)
            if not ok then F.Error("CircleHUD.Tick",err) end
        end

        if S.AimEnabled and F.Aim and F.Aim.Tick then
            if now>=(F.AimDue or 0)-0.000001 or (F.AimLastTick and now<F.AimLastTick) then
                local ok,err=pcall(F.Aim.Tick,now)
                if not ok then F.Error("Aim.Tick",err) end
                F.AimLastTick=now
                F.AimDue=now+((pawn and pawn.bIsWeaponFiring) and 0.011 or 0.05)
                if not (pawn and pawn.bIsWeaponFiring) then F.AimLastClock=nil end
            end
        end
        if F.Magic then
            local ok,err=pcall(F.Magic.Tick,now)
            if not ok then F.Error("Magic.Tick",err) end
        end
    end
    if S.WallEnabled and F.Wall and (not F.Wall.Due or now>=F.Wall.Due) then
        local ok,err=pcall(F.Wall.Tick,now)
        if not ok then F.Error("Wall.Tick",err) end
        F.Wall.Due=now+0.30
    end
end
F.NextInterval=function(now)
    if _G.LicenseValid~=true then return 0.50 end
    local nextDelay=0.50
    if S.WallEnabled and F.Wall then
        nextDelay=math.min(nextDelay,math.max(0.03,(F.Wall.Due or now)-now))
    end
    if S.AimEnabled then nextDelay=math.min(nextDelay,math.max(0.001,(F.AimDue or now)-now)) end

    if F.CircleHUD then nextDelay=math.min(nextDelay,F.CircleHUD.NextInterval(now)) end
    if F.Magic then nextDelay=math.min(nextDelay,F.Magic.NextInterval(now)) end
    return nextDelay
end

-- Complete DrawDyeing/Highlight/IdeaOutline implementation from 3.lua.
do
    local F=_G.LunarFeatures
    local valid=g_vipserver_ESPValid
    local classes={}
    for _,name in ipairs({"SkeletalMeshComponent","StaticMeshComponent"}) do
        local ok,value=pcall(import,name)
        if ok and value then classes[#classes+1]=value end
    end
    local W={Meshes={},Pawns={},LastTick=-999,LastCleanup=-999,CleanupInterval=1/60,ConsoleWorld=nil,Applied=0}
    F.Wall=W
    local properties={
        {"SetDrawDyeing","bDrawDyeing"},{"SetDrawHighlight","bDrawHighlight"},
        {"SetDrawIdeaOutline","bDrawIdeaOutline"},{"SetRenderCustomDepth","bRenderCustomDepth"}
    }
    local function calls(vis,occ)
        return {
            {"SetDrawDyeing",true},{"SetDrawDyeingMode",1},{"SetVisibleDyeingColor",vis},{"SetOccludedDyeingColor",occ},
            {"SetDyeingColorFadeDistance",99999.0},{"SetDyeingColorMinMaxDistance",0.0,99999.0},
            {"SetDrawHighlight",true},{"OverrideHighlightColor",vis},{"SetHighlightCanBeOccluded",false},
            {"SetDrawIdeaOutline",true},{"SetIdeaOutlineNew",true},{"SetIdeaOutlineOcclusionHighlight",true},
            {"OverrideIdeaOutlineColor",vis},{"SetIdeaOutlineOcclusionColor",occ},{"OverrideIdeaOutlineThickness",20.0},
            {"SetIdeaOverrideOutlineAndOcclusion",true},{"SetRenderCustomDepth",true},{"SetCustomDepthStencilValue",255}
        }
    end
    -- Wall shader colors retain the working intensity 100 and alpha 100.
    -- Slot 6 uses the supplied saffron RGB (100,1,0); slot 7 is red.
    local palette={{100,0,35},{100,100,100},{0,100,100},{0,100,0},
        {100,100,0},{100,1,0},{100,0,0}}
    W.Palette=palette
    local colorCalls
    W.UpdateColors=function()
        local a=palette[F.Settings.WallVisible] or palette[1]
        local b=palette[F.Settings.WallOccluded] or palette[2]
        local vis=g_vipserver_ESPColor(a[1],a[2],a[3],100)
        local occ=g_vipserver_ESPColor(b[1],b[2],b[3],100)
        colorCalls=calls(vis,occ)
        W.ColorGen=(W.ColorGen or 0)+1
        W.LastTick=-999
    end
    W.UpdateColors()
    local function invoke(mesh,call)
        local method=mesh[call[1]]
        if not method then return end
        if call[3]~=nil then method(mesh,call[2],call[3]) else method(mesh,call[2]) end
    end
    local function restore(mesh,state)
        if not valid(mesh) then return end
        for _,pair in ipairs(properties) do
            pcall(function() if mesh[pair[1]] then mesh[pair[1]](mesh,state[pair[2]]==true) end end)
        end
    end
    W.Stop=function()
        for mesh,state in pairs(W.Meshes) do restore(mesh,state) end
        W.Meshes={};W.Pawns={};W.CompAt=setmetatable({},{__mode="k"})
        W.LastTick=-999;W.LastCleanup=-999;W.Due=0;W.ConsoleWorld=nil;W.LastCvarTime=nil;W.WasFighting=false
    end
    local function isBotPawn(pawn)
        if not (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.HideBots == true) then return false end
        local ok, res = pcall(function()
            local k = g_vipserver_ESPGetPlayerKey(pawn)
            return g_vipserver_ESPIsBot(pawn, k)
        end)
        return ok and res == true
    end
    local function relevant(pawn,myLocation,maxRange,pc)
        if isBotPawn(pawn) then return false end
        local entry=ESPShared.GetFrameRecord(pawn)
        return entry.Alive and ESPShared.InRange(entry,myLocation,maxRange)
            and pc and ESPShared.ProbeActor(pc,pawn).OnScreen
    end
    W.Cleanup=function(myLocation,maxRange,pc)
        for pawn,meshes in pairs(W.Pawns) do
            if not relevant(pawn,myLocation,maxRange,pc) then
                for mesh in pairs(meshes) do
                    local state=W.Meshes[mesh]
                    if state then restore(mesh,state);W.Meshes[mesh]=nil end
                end
                W.Pawns[pawn]=nil
            end
        end
    end
    local function apply(mesh,pawn,seen)
        if not valid(mesh) or seen[mesh] then return end
        seen[mesh]=true
        local original=W.Meshes[mesh]
        if not original then
            original={}
            for _,pair in ipairs(properties) do pcall(function() original[pair[2]]=mesh[pair[2]]==true end) end
            W.Meshes[mesh]=original
        end
        if original.Pawn and original.Pawn~=pawn then
            local old=W.Pawns[original.Pawn]
            if old then old[mesh]=nil;if next(old)==nil then W.Pawns[original.Pawn]=nil end end
        end
        original.Pawn=pawn
        local owned=W.Pawns[pawn]
        if not owned then owned={};W.Pawns[pawn]=owned end
        owned[mesh]=true
        if original.ColorGen == W.ColorGen and original.LastApply and (os.clock() - original.LastApply) < 2.2 then
            return
        end
        for _,call in ipairs(colorCalls) do
            local ok,err=pcall(invoke,mesh,call)
            if not ok then F.Error("Wall."..call[1],err) end
        end
        original.ColorGen = W.ColorGen
        original.LastApply = os.clock()
        W.Applied=W.Applied+1
    end
    W.Tick=function(now,me,pc)
        if not F.Settings.WallEnabled then return end
        now=now or F.Now()
        me=me or g_vipserver_ESPGetLocalCharacter()
        pc=pc or g_vipserver_ESPGetController()
        if not valid(me) or not valid(pc) then
            if next(W.Meshes) then W.Stop() end
            W.ConsoleWorld=nil;W.LastCvarTime=nil;W.WasFighting=false;W.LastTick=-999
            return
        end
        local maxRange=tonumber(_G.g_vipserver_VIPShotESP.MaxRangeMeters) or 450.0
        if maxRange~=maxRange or maxRange<=0 or maxRange==math.huge then maxRange=450.0 end
        local myLocation=ESPShared.GetFrameRecord(me).Location
        if now<W.LastCleanup or now-W.LastCleanup>=W.CleanupInterval-0.000001 then
            W.Cleanup(myLocation,maxRange,pc);W.LastCleanup=now
        end
        if now>=W.LastTick and now-W.LastTick<0.45-0.000001 then return end
        W.LastTick=now
        local world=g_vipserver_ESPWorld()
        local fighting = GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus() == true or false
        if fighting and not W.WasFighting then
            W.ColorGen = (W.ColorGen or 0) + 1
            W.CompAt = setmetatable({}, {__mode = "k"})
            W.ConsoleWorld = nil
        end
        if world~=W.ConsoleWorld or (fighting and not W.WasFighting) then
            local ok=pcall(function()
                if not world or not UKismetSystemLibrary.ExecuteConsoleCommand then return end
                for _,command in ipairs({"r.EnableDrawDyeingColor 1","r.CustomDepth 3","r.IdeaOutline.Enable 1","r.Highlight.Enable 1"}) do
                    UKismetSystemLibrary.ExecuteConsoleCommand(world,command)
                end
            end)
            if ok and world then W.ConsoleWorld=world; W.LastCvarTime=now end
        end
        W.WasFighting = fighting
        local pawns=ESPShared.GetFramePawns()
        if not pawns then return end
        local seen={}
        local myTeam=tonumber(me.TeamID) or 0
        for _,pawn in pairs(pawns) do
            local pTeam=tonumber(pawn and pawn.TeamID) or 0
            local sameTeam=(myTeam>0 and pTeam>0 and myTeam==pTeam)
            if valid(pawn) and pawn~=me and not sameTeam and relevant(pawn,myLocation,maxRange,pc) then
                W.CompAt = W.CompAt or setmetatable({},{__mode="k"})
                local pcache = W.Pawns[pawn]
                local lastComp = W.CompAt[pawn]
                if not pcache or not lastComp or (now - lastComp) >= 2.5 then
                    local pMesh = pawn.Mesh
                    if pMesh then apply(pMesh, pawn, seen) end
                    local avatar = pawn.CharacterAvatarComp2_BP or (pawn.getAvatarComponent2 and pawn:getAvatarComponent2())
                    if avatar and avatar.GetMeshCompBySlot then
                        for slot=0,7 do
                            local okS, sm = pcall(avatar.GetMeshCompBySlot, avatar, slot)
                            if okS and sm then apply(sm, pawn, seen) end
                        end
                    end
                    if pawn.GetComponentsByClass then
                        for _,class in ipairs(classes) do
                            local okC, components = pcall(pawn.GetComponentsByClass, pawn, class)
                            if okC and components then
                                for i=0,components:Num()-1 do apply(components:Get(i),pawn,seen) end
                            end
                        end
                    end
                    if pawn.GetCurrentWeapon then
                        local okW, weapon = pcall(pawn.GetCurrentWeapon, pawn)
                        if okW and valid(weapon) and weapon.Mesh then apply(weapon.Mesh, pawn, seen) end
                    end
                    W.CompAt[pawn] = now
                else
                    for m in pairs(pcache) do
                        apply(m, pawn, seen)
                    end
                end
            end
        end
        for mesh,state in pairs(W.Meshes) do
            if not seen[mesh] then
                restore(mesh,state);W.Meshes[mesh]=nil
                local owned=W.Pawns[state.Pawn]
                if owned then owned[mesh]=nil;if next(owned)==nil then W.Pawns[state.Pawn]=nil end end
            end
        end
    end
    _G.StartWallhack=function() F.SetWall(true) end
    _G.StopWallhack=function() F.SetWall(false) end
end

do
local AimV2,AimGameplayStatics,AimMath,AimUI
pcall(function() AimV2=import("Vector2D") end)
pcall(function() AimGameplayStatics=import("GameplayStatics") end)
pcall(function() AimMath=import("KismetMathLibrary") end)
pcall(function() AimUI=require("client.common.ui_util") end)
_G.XthrlenConfig = _G.XthrlenConfig or {}
_G.XthrlenState = _G.XthrlenState or {}
_G.XthrlenState.CustomTextData = _G.XthrlenState.CustomTextData or {}

_G.XthrlenConfig.AimTouchEnable        = _G.LunarFeatures.Settings.AimEnabled
_G.XthrlenConfig.AimTouchHipfire       = true
_G.XthrlenConfig.AimTouchScopeAll      = true
_G.XthrlenConfig.AimTouchHipVisCheck   = true
_G.XthrlenConfig.AimTouchScopeVisCheck = true
_G.XthrlenConfig.AimTouchHipIgKnock    = true
_G.XthrlenConfig.AimTouchScopeIgKnock  = true

_G.XthrlenConfig.AimTouchHipIgBot      = false
_G.XthrlenConfig.AimTouchScopeIgBot    = false
_G.XthrlenConfig.AimTouchSG            = false
_G.XthrlenConfig.AimTouchSGAutoFire    = false
_G.XthrlenConfig.AimTouchSGVisCheck    = true
_G.XthrlenConfig.AimTouchSGIgKnock     = true
_G.XthrlenConfig.AimTouchSGIgBot       = false
_G.XthrlenConfig.AimTouchScopeSniper   = false
_G.XthrlenConfig.AimTouchSniperVisCheck = true
_G.XthrlenConfig.AimTouchSniperIgKnock  = true
_G.XthrlenConfig.AimTouchSniperIgBot    = false
_G.XthrlenConfig.AimTouchMortar        = false
_G.XthrlenConfig.EspFovCircle          = false

_G.XthrlenState.CustomTextData.AimTouchHipPrio    = 1
_G.XthrlenState.CustomTextData.AimTouchHipBone    = 1
_G.XthrlenState.CustomTextData.AimTouchHipCond    = 1
_G.XthrlenState.CustomTextData.AimTouchHipSpeed   = _G.LunarFeatures.Settings.AimSpeed
_G.XthrlenState.CustomTextData.AimTouchHipDist    = 120
_G.XthrlenState.CustomTextData.AimTouchHipFOV     = 30

_G.XthrlenState.CustomTextData.AimTouchScopePrio   = 1
_G.XthrlenState.CustomTextData.AimTouchScopeBone   = 1
_G.XthrlenState.CustomTextData.AimTouchScopeCond   = 1
_G.XthrlenState.CustomTextData.AimTouchScopeSpeed  = _G.LunarFeatures.Settings.AimSpeed
_G.XthrlenState.CustomTextData.AimTouchScopeDist   = 120
_G.XthrlenState.CustomTextData.AimTouchScopeFOV    = 30
_G.XthrlenState.CustomTextData.AimTouchScopePred   = 1

_G.XthrlenState.offPitch = _G.XthrlenState.offPitch or 0
_G.XthrlenState.offYaw   = _G.XthrlenState.offYaw   or 0

local function clampAngles(angles)
    if angles.Pitch > 180 then angles.Pitch = angles.Pitch - 360 end
    if angles.Pitch < -180 then angles.Pitch = angles.Pitch + 360 end

    if angles.Pitch < -75 then
        angles.Pitch = -75
    elseif angles.Pitch > 75 then
        angles.Pitch = 75
    end

    while angles.Yaw < -180 do angles.Yaw = angles.Yaw + 360 end
    while angles.Yaw > 180  do angles.Yaw = angles.Yaw - 360 end

    return angles
end

_G.GetEnemyTargetsFromActors = function(radius)
    local result = {}
    local player = GameplayData.GetPlayerCharacter()
    if not (slua and slua.isValid and slua.isValid(player)) then return result end

    local allCharacters = {}
    if GameplayData.GetAllPlayerCharacters then
        allCharacters = GameplayData.GetAllPlayerCharacters()
    elseif GameplayData.GameCharacters then
        for _, char in pairs(GameplayData.GameCharacters) do table.insert(allCharacters, char) end
    end

    local myTeam = player:GetTeamID()
    for _, actor in pairs(allCharacters) do
        if slua.isValid(actor) and actor ~= player and actor.GetTeamID and actor:IsAlive() then
            if actor:GetTeamID() ~= myTeam then
                local dist = player:GetDistanceTo(actor)
                if dist <= radius then
                    table.insert(result, actor)
                end
            end
        end
    end
    return result
end


_G.Aye641GetBonePos = function(target, selBoneName, boneIdx)
    if not target then return nil end
    local pos = nil
    pcall(function()
        if type(target.GetBonePos) == "function" then
            pos = target:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
        end
    end)
    if (not pos or (pos.X == 0 and pos.Y == 0 and pos.Z == 0)) and target.Mesh then
        pcall(function()
            if type(target.Mesh.GetSocketLocation) == "function" then
                pos = target.Mesh:GetSocketLocation(selBoneName)
            end
        end)
    end
    if not pos or (pos.X == 0 and pos.Y == 0 and pos.Z == 0) then
        pcall(function()
            if type(target.GetSocketLocation) == "function" then
                pos = target:GetSocketLocation(selBoneName)
            end
        end)
    end
    if pos and (pos.X ~= 0 or pos.Y ~= 0 or pos.Z ~= 0) then
        local zOff = (boneIdx == 1) and -5.5 or 0.0
        return {X = pos.X, Y = pos.Y, Z = pos.Z + zOff}
    end
    local loc = nil
    pcall(function()
        if type(target.K2_GetActorLocation) == "function" then
            loc = target:K2_GetActorLocation()
        end
    end)
    if not loc then return nil end
    local halfH = 88.0
    pcall(function()
        local cap = target.CapsuleComponent
        if cap and type(cap.GetScaledCapsuleHalfHeight) == "function" then
            local h = tonumber(cap:GetScaledCapsuleHalfHeight())
            if h and h > 15 and h < 150 then halfH = h end
        end
    end)
    local zOff = 0.0
    if boneIdx == 1 then zOff = halfH * 0.78
    elseif boneIdx == 2 then zOff = halfH * 0.28
    elseif boneIdx == 3 then zOff = halfH * 0.10
    elseif boneIdx == 5 then zOff = -halfH * 0.45 end
    return {X = loc.X, Y = loc.Y, Z = loc.Z + zOff}
end

_G.Aye641IsWeaponAuto = function(weapon)
    if not (slua and slua.isValid and slua.isValid(weapon)) then return false end
    local isAuto = false
    pcall(function()
        local function checkMode(v)
            if v == nil then return nil end
            if type(v) == "boolean" then return v end
            if type(v) == "number" then
                if v == 2 or v == 3 then return true end
                if v == 0 then return false end
                return nil
            end
            local s = tostring(v):lower()
            if s:find("auto", 1, true) then return true end
            if s:find("single", 1, true) or s:find("semi", 1, true) then return false end
            return nil
        end
        local function tryVal(v)
            local r = checkMode(v)
            if r ~= nil then isAuto = r; return true end
            return false
        end
        if weapon.GetFireMode then local ok, v = pcall(function() return weapon:GetFireMode() end); if ok and tryVal(v) then return end end
        if weapon.GetShootMode then local ok, v = pcall(function() return weapon:GetShootMode() end); if ok and tryVal(v) then return end end
        if tryVal(weapon.FireMode) or tryVal(weapon.CurFireMode) or tryVal(weapon.CurrentFireMode) or tryVal(weapon.ShootMode) or tryVal(weapon.CurShootMode) then return end
        local comp = weapon.ShootWeaponComponent or weapon.ShootWeaponEntityComp
        if comp then
            if comp.bAuto == true or comp.bIsAuto == true then isAuto = true; return end
            if comp.GetFireMode then local ok, v = pcall(function() return comp:GetFireMode() end); if ok and tryVal(v) then return end end
            if comp.GetShootMode then local ok, v = pcall(function() return comp:GetShootMode() end); if ok and tryVal(v) then return end end
            if tryVal(comp.FireMode) or tryVal(comp.CurFireMode) or tryVal(comp.CurrentFireMode) or tryVal(comp.ShootMode) then return end
        end
    end)
    return isAuto
end

_G.Aye641ClassifyWeapon = function(weapon)
    local isShotgun, isSniper, isMortar = false, false, false
    if not (slua and slua.isValid and slua.isValid(weapon)) then return isShotgun, isSniper, isMortar end
    local wID = 0
    local wName = ""
    pcall(function()
        if type(weapon.GetWeaponID) == "function" then
            wID = tonumber(weapon:GetWeaponID()) or 0
        end
        if wID == 0 and weapon.WeaponID ~= nil then
            wID = tonumber(weapon.WeaponID) or 0
        end
        if wID == 0 and weapon.RepWeaponID ~= nil then
            wID = tonumber(weapon.RepWeaponID) or 0
        end
        if wID == 0 and weapon.ItemDefineID and weapon.ItemDefineID.TypeSpecificID ~= nil then
            wID = tonumber(weapon.ItemDefineID.TypeSpecificID) or 0
        end
        if type(weapon.GetWeaponName) == "function" then
            wName = tostring(weapon:GetWeaponName() or "")
        end
    end)
    local wLower = wName:lower()

    if wLower:find("mortar") or wLower:find("cối") then
        isMortar = true
    end

    local isBoltSniper = wLower:find("kar98", 1, true) or wLower:find("m24", 1, true) or wLower:find("awm", 1, true)
        or wLower:find("mosin", 1, true) or wLower:find("win94", 1, true) or wLower:find("amr", 1, true)
        or wLower:find("dsr", 1, true) or wLower:find("m200", 1, true)
        or wID == 1030001 or wID == 1030002 or wID == 1030003 or wID == 1030011 or wID == 1030012 or wID == 1030015

    local isDMR = (not isBoltSniper) and (
        (wID >= 1030000 and wID < 1040000)
        or (wID >= 103000 and wID < 104000)
        or wLower:find("sks", 1, true) or wLower:find("slr", 1, true)
        or wLower:find("mini", 1, true) or wLower:find("mk14", 1, true) or wLower:find("мк14", 1, true)
        or wLower:find("qbu", 1, true) or wLower:find("mk12", 1, true) or wLower:find("vss", 1, true)
        or wLower:find("dmr", 1, true) or wLower:find("sniper", 1, true)
    )

    if isBoltSniper then
        isSniper = true
    elseif isDMR then
        -- DMRs in Auto fire mode use normal aim; DMRs in Single fire mode use Sniper aim
        if not _G.Aye641IsWeaponAuto(weapon) then
            isSniper = true
        end
    end

    -- Shotguns only (104xxxx / 104xxx), never override DMR/Sniper or Mortar
    if not isSniper and not isMortar then
        if (wID >= 1040000 and wID < 1050000)
            or (wID >= 104000 and wID < 105000)
            or wName:find("S686") or wName:find("S1897") or wName:find("S12")
            or wName:find("DBS") or wName:find("M1014") or wName:find("NS2000")
            or wName:find("DP12") or wName:find("M1887") or wName:find("AA12")
            or wName:find("Saiga") or wLower:find("shotgun")
            or wLower:find("shot_gun") or wLower:find("sawed") then
            isShotgun = true
        end
    end
    return isShotgun, isSniper, isMortar
end

_G.Aye641ResolveVisibleBone = function(pc, player, camLoc, target, selBoneName, boneIdx)
    if not _G.Aye641GetBonePos or not target then return false, nil end
    local headPos = _G.Aye641GetBonePos(target, "head", 1)
    if not headPos or (headPos.X == 0 and headPos.Y == 0 and headPos.Z == 0) then
        headPos = _G.Aye641GetBonePos(target, "Head", 1)
    end
    local prefPos = (selBoneName == "head" or selBoneName == "Head") and headPos or _G.Aye641GetBonePos(target, selBoneName, boneIdx)
    if not prefPos or (prefPos.X == 0 and prefPos.Y == 0 and prefPos.Z == 0) then
        prefPos = headPos
    end

    local ksl = KismetSystemLibrary
    local canTrace = (ksl ~= nil and type(ksl.LineTraceSingle) == "function" and type(HitResult) == "function")
    local world = nil
    local traceCh = nil
    local ignoreArr = nil

    if canTrace then
        pcall(function()
            world = (player and type(player.GetWorld) == "function" and player:GetWorld())
                or (pc and type(pc.GetWorld) == "function" and pc:GetWorld())
            local ett = UEnums and UEnums.ETraceTypeQuery
            if ett then
                traceCh = ett.TraceTypeQuery1 or ett.TraceTypeQuery_Visibility or ett.Visibility or ett[1]
            end
            if not traceCh then traceCh = 0 end
            if slua and type(slua.Array) == "function" and UEnums and UEnums.EPropertyClass then
                local actorCls = UClass and UClass.Load and UClass.Load("/Script/Engine.Actor") or nil
                ignoreArr = actorCls and slua.Array(UEnums.EPropertyClass.Object, actorCls) or slua.Array(UEnums.EPropertyClass.Object)
                if player then ignoreArr:Add(player) end
                if target then
                    ignoreArr:Add(target)
                    local tw = target.WeaponManagerComponent and target.WeaponManagerComponent.CurrentWeaponReplicated
                    if tw then ignoreArr:Add(tw) end
                end
                local w = player and player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
                if w then ignoreArr:Add(w) end
            end
        end)
        if not world or not ignoreArr then canTrace = false end
    end

    local function toVec(v)
        if type(FVector) == "function" then
            return FVector(v.X, v.Y, v.Z)
        end
        return v
    end

    -- When leaning/peeking behind cover, check from camLoc, camera-forward peek (PlayerCameraManager), leaned head (+-14/26/38cm +8cm Z), and Scope/Muzzle sockets
    local eyeOrigins = { camLoc }
    pcall(function()
        local pHead = _G.Aye641GetBonePos(player, "head", 1)
        if not pHead or (pHead.X == 0 and pHead.Y == 0 and pHead.Z == 0) then
            pHead = _G.Aye641GetBonePos(player, "Head", 1)
        end
        local eyeHead = nil
        local crx, cry = nil, nil
        if pHead and (pHead.X ~= 0 or pHead.Y ~= 0 or pHead.Z ~= 0) then
            eyeHead = { X = pHead.X, Y = pHead.Y, Z = pHead.Z + 6.0 }
            eyeOrigins[#eyeOrigins + 1] = eyeHead
            eyeOrigins[#eyeOrigins + 1] = { X = pHead.X, Y = pHead.Y, Z = pHead.Z + 14.0 }
            local cdx, cdy = pHead.X - camLoc.X, pHead.Y - camLoc.Y
            local chor = math.sqrt(cdx * cdx + cdy * cdy)
            if chor > 1e-3 then
                crx, cry = -cdy / chor, cdx / chor
                for _, lat in ipairs({14.0, 26.0, 38.0}) do
                    eyeOrigins[#eyeOrigins + 1] = { X = eyeHead.X + crx * lat, Y = eyeHead.Y + cry * lat, Z = eyeHead.Z }
                    eyeOrigins[#eyeOrigins + 1] = { X = eyeHead.X - crx * lat, Y = eyeHead.Y - cry * lat, Z = eyeHead.Z }
                end
            end
        end
        if KismetMathLibrary and type(KismetMathLibrary.GetForwardVector) == "function" and pc then
            local camRot = nil
            pcall(function()
                if UGameplayStatics and type(UGameplayStatics.GetPlayerCameraManager) == "function" then
                    local cm = UGameplayStatics.GetPlayerCameraManager(pc, 0)
                    if cm and type(cm.GetCameraRotation) == "function" then
                        camRot = cm:GetCameraRotation()
                    end
                end
            end)
            if not camRot then
                local okR, _, r2 = pcall(pc.GetPlayerViewPoint, pc)
                if okR and r2 then camRot = r2 end
            end
            if camRot then
                local okF, fwd = pcall(KismetMathLibrary.GetForwardVector, camRot)
                if okF and fwd and tonumber(fwd.X) then
                    local push = eyeHead and math.min(240.0, math.max(55.0, math.sqrt((eyeHead.X - camLoc.X)^2 + (eyeHead.Y - camLoc.Y)^2))) or 130.0
                    local camEye = { X = camLoc.X + fwd.X * push, Y = camLoc.Y + fwd.Y * push, Z = camLoc.Z + fwd.Z * push }
                    eyeOrigins[#eyeOrigins + 1] = camEye
                    eyeOrigins[#eyeOrigins + 1] = { X = camLoc.X + fwd.X * (push + 30.0), Y = camLoc.Y + fwd.Y * (push + 30.0), Z = camLoc.Z + fwd.Z * (push + 30.0) }
                    local okRV, rVec = pcall(KismetMathLibrary.GetRightVector, camRot)
                    if okRV and rVec and tonumber(rVec.X) then
                        for _, lat in ipairs({22.0, 36.0}) do
                            eyeOrigins[#eyeOrigins + 1] = { X = camEye.X + rVec.X * lat, Y = camEye.Y + rVec.Y * lat, Z = camEye.Z + rVec.Z * lat }
                            eyeOrigins[#eyeOrigins + 1] = { X = camEye.X - rVec.X * lat, Y = camEye.Y - rVec.Y * lat, Z = camEye.Z - rVec.Z * lat }
                        end
                    elseif crx and cry then
                        for _, lat in ipairs({22.0, 36.0}) do
                            eyeOrigins[#eyeOrigins + 1] = { X = camEye.X + crx * lat, Y = camEye.Y + cry * lat, Z = camEye.Z }
                            eyeOrigins[#eyeOrigins + 1] = { X = camEye.X - crx * lat, Y = camEye.Y - cry * lat, Z = camEye.Z }
                        end
                    end
                end
            end
        end
        local w = player and player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
        if not w and player and type(player.GetCurrentShootWeapon) == "function" then
            w = player:GetCurrentShootWeapon()
        end
        if w and type(w.GetSocketLocation) == "function" then
            for _, sockName in ipairs({"Scope", "Muzzle"}) do
                local okS, sp = pcall(w.GetSocketLocation, w, sockName)
                if okS and sp and (sp.X ~= 0 or sp.Y ~= 0 or sp.Z ~= 0) then
                    eyeOrigins[#eyeOrigins + 1] = sp
                end
            end
        end
    end)

    local function isPointVisible(pt)
        if not pt or (pt.X == 0 and pt.Y == 0 and pt.Z == 0) then return false end
        if canTrace then
            local vis = false
            local okTrace = pcall(function()
                for _, origin in ipairs(eyeOrigins) do
                    local hit = HitResult()
                    local gotHit = ksl.LineTraceSingle(world, toVec(origin), toVec(pt), traceCh, false, ignoreArr, 0, hit, true)
                    if not gotHit then
                        vis = true
                        return
                    else
                        local hitActor = (type(hit.GetActor) == "function" and hit:GetActor()) or hit.Actor or nil
                        if hitActor == target then
                            vis = true
                            return
                        end
                    end
                end
            end)
            if okTrace then return vis end
        end
        local los = false
        pcall(function()
            if pc and pc:LineOfSightTo(target) then los = true end
        end)
        return los
    end

    -- 1. If user chose a non-head bone and it's visible, use it first
    if selBoneName ~= "head" and selBoneName ~= "Head" and isPointVisible(prefPos) then
        return true, prefPos, selBoneName
    end

    -- 2. Probe 5 points on Head (center, left/right +-6.5cm, top +5.5cm, chin -4.0cm)
    if headPos and (headPos.X ~= 0 or headPos.Y ~= 0 or headPos.Z ~= 0) then
        local dx = headPos.X - camLoc.X
        local dy = headPos.Y - camLoc.Y
        local horiz = math.sqrt(dx * dx + dy * dy)
        local rx = (horiz > 1e-3) and (-dy / horiz) or 1.0
        local ry = (horiz > 1e-3) and (dx / horiz) or 0.0

        local probes = {
            { X = headPos.X,            Y = headPos.Y,            Z = headPos.Z },
            { X = headPos.X + rx * 3.5, Y = headPos.Y + ry * 3.5, Z = headPos.Z },
            { X = headPos.X - rx * 3.5, Y = headPos.Y - ry * 3.5, Z = headPos.Z },
            { X = headPos.X + rx * 7.0, Y = headPos.Y + ry * 7.0, Z = headPos.Z },
            { X = headPos.X - rx * 7.0, Y = headPos.Y - ry * 7.0, Z = headPos.Z },
            { X = headPos.X,            Y = headPos.Y,            Z = headPos.Z + 4.0 },
            { X = headPos.X,            Y = headPos.Y,            Z = headPos.Z + 8.5 },
            { X = headPos.X,            Y = headPos.Y,            Z = headPos.Z + 12.0 },
            { X = headPos.X,            Y = headPos.Y,            Z = headPos.Z + 14.5 },
            { X = headPos.X,            Y = headPos.Y,            Z = headPos.Z - 3.5 },
            { X = headPos.X + rx * 4.5, Y = headPos.Y + ry * 4.5, Z = headPos.Z + 5.5 },
            { X = headPos.X - rx * 4.5, Y = headPos.Y - ry * 4.5, Z = headPos.Z + 5.5 },
            { X = headPos.X + rx * 4.0, Y = headPos.Y + ry * 4.0, Z = headPos.Z + 11.5 },
            { X = headPos.X - rx * 4.0, Y = headPos.Y - ry * 4.0, Z = headPos.Z + 11.5 },
        }

        if isPointVisible(probes[1]) then
            return true, headPos, "head", false
        end

        for idx = 2, #probes do
            if isPointVisible(probes[idx]) then
                return true, probes[idx], nil, true
            end
        end
    end

    -- 3. If head is covered, fall back to whichever body/limb bone or visible edge is exposed
    local refX, refY = camLoc.X, camLoc.Y
    local torsoBones = { spine_03 = true, spine_02 = true, spine_01 = true, pelvis = true }
    for _, bName in ipairs({"spine_03", "spine_02", "spine_01", "pelvis", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"}) do
        local bp = _G.Aye641GetBonePos(target, bName, 2)
        if bp and (bp.X ~= 0 or bp.Y ~= 0 or bp.Z ~= 0) then
            if isPointVisible(bp) then
                return true, bp, bName
            end
            local bdx = bp.X - refX
            local bdy = bp.Y - refY
            local bhor = math.sqrt(bdx * bdx + bdy * bdy)
            local brx = (bhor > 1e-3) and (-bdy / bhor) or 1.0
            local bry = (bhor > 1e-3) and (bdx / bhor) or 0.0
            local offsets = torsoBones[bName]
                and { {12, 0}, {-12, 0}, {18, 0}, {-18, 0}, {0, 8} }
                or  { {6, 0}, {-6, 0} }
            for _, off in ipairs(offsets) do
                local edgePt = { X = bp.X + brx * off[1], Y = bp.Y + bry * off[1], Z = bp.Z + off[2] }
                if isPointVisible(edgePt) then
                    return true, edgePt, nil, true
                end
            end
        end
    end

    return false, nil
end

_G.Aye641BallisticSolve = function(player, bestTarget, weapon, camLoc, finalBonePos, predScale, isEdgeProbe)
    if not finalBonePos then return finalBonePos end
    local bx, by, bz = finalBonePos.X, finalBonePos.Y, finalBonePos.Z

    local function readVel(actor)
        local vx, vy, vz = 0, 0, 0
        if not actor then return vx, vy, vz end
        pcall(function()
            if type(actor.GetVelocity) == "function" then
                local v = actor:GetVelocity()
                if v then vx, vy, vz = tonumber(v.X) or 0, tonumber(v.Y) or 0, tonumber(v.Z) or 0 end
            end
            if vx == 0 and vy == 0 and vz == 0 then
                local veh = actor.CurrentVehicle
                if veh and type(veh.GetVelocity) == "function" then
                    local v = veh:GetVelocity()
                    if v then vx, vy, vz = tonumber(v.X) or 0, tonumber(v.Y) or 0, tonumber(v.Z) or 0 end
                elseif actor.RootComponent and type(actor.RootComponent.GetComponentVelocity) == "function" then
                    local v = actor.RootComponent:GetComponentVelocity()
                    if v then vx, vy, vz = tonumber(v.X) or 0, tonumber(v.Y) or 0, tonumber(v.Z) or 0 end
                end
            end
        end)
        return vx, vy, vz
    end

    local tvx, tvy, tvz = readVel(bestTarget)
    local pvx, pvy, pvz = readVel(player)

    local bulletSpeed = 80000.0
    pcall(function()
        if weapon and weapon.ShootWeaponEntityComp then
            local comp = weapon.ShootWeaponEntityComp
            local spd = comp.BulletFireSpeed or comp.BulletSpeed or comp.InitialSpeed
            if type(spd) == "number" and spd > 10 then
                bulletSpeed = (spd < 1000) and (spd * 100.0) or spd
            end
        end
        if bulletSpeed == 80000.0 and weapon and type(weapon.GetWeaponName) == "function" then
            local wn = tostring(weapon:GetWeaponName() or ""):lower()
            if wn:find("mk14",1,true) or wn:find("slr",1,true) or wn:find("sks",1,true) then bulletSpeed = 85300.0
            elseif wn:find("m416",1,true) or wn:find("scar",1,true) or wn:find("aug",1,true) or wn:find("qbz",1,true) or wn:find("g36",1,true) or wn:find("famas",1,true) then bulletSpeed = 88000.0
            elseif wn:find("akm",1,true) or wn:find("m762",1,true) or wn:find("beryl",1,true) or wn:find("groza",1,true) or wn:find("ace32",1,true) or wn:find("honey",1,true) then bulletSpeed = 71500.0
            elseif wn:find("awm",1,true) or wn:find("m24",1,true) or wn:find("kar",1,true) or wn:find("amr",1,true) or wn:find("mosin",1,true) or wn:find("mini",1,true) or wn:find("qbu",1,true) then bulletSpeed = 90000.0
            elseif wn:find("vss",1,true) then bulletSpeed = 33000.0
            elseif wn:find("ump",1,true) or wn:find("uzi",1,true) or wn:find("vector",1,true) or wn:find("thompson",1,true) or wn:find("bizon",1,true) or wn:find("mp5",1,true) or wn:find("p90",1,true) then bulletSpeed = 42000.0
            elseif wn:find("s12",1,true) or wn:find("s686",1,true) or wn:find("s1897",1,true) or wn:find("dbs",1,true) or wn:find("ns2000",1,true) then bulletSpeed = 36000.0
            end
        end
    end)

    -- Advance camera origin by one tick of our velocity; combine target velocity with mild relative compensation
    local cx = camLoc.X + pvx * 0.012
    local cy = camLoc.Y + pvy * 0.012
    local cz = camLoc.Z + pvz * 0.012

    local rvx = tvx
    local rvy = tvy
    local rvz = tvz

    local dx0, dy0, dz0 = bx - cx, by - cy, bz - cz
    local distCm = math.sqrt(dx0*dx0 + dy0*dy0 + dz0*dz0)
    local pMul = (predScale == nil) and 1.0 or predScale
    local t = distCm / bulletSpeed
    local px, py, pz = bx, by, bz

    for _ = 1, 4 do
        if pMul > 0 then
            px = bx + rvx * t * pMul
            py = by + rvy * t * pMul
            pz = bz + rvz * t * pMul
        end
        local ddx, ddy, ddz = px - cx, py - cy, pz - cz
        local d = math.sqrt(ddx*ddx + ddy*ddy + ddz*ddz)
        t = d / bulletSpeed
    end

    -- Distance-based downward compensation relative to the selected bone:
    -- 1) Exposed edge/crown (макушка): zOffset = 0.0 so aim stays above cover
    -- 2) 0-20m: -4.0cm -> -2.4cm (preserves center-head hits at close range)
    -- 3) 20-100m: smooth C0 ramp + 21-30cm lower drop across 30-90m (fixes high shots)
    -- 4) >=100m: direct ballistic/recoil formula + excess gravity drop beyond 100m zero
    local distM = distCm / 100.0
    local zOffset = 0.0
    if not isEdgeProbe then
        if distM <= 20.0 then
            zOffset = -4.0 + (math.max(0.0, distM) / 20.0) * 1.6
        elseif distM < 100.0 then
            local u = (distM - 20.0) / 80.0
            local baseArc = (-2.4 + 92.4 * u) + (14.0 * math.sin(math.pi * u))
            local dropBump = 30.0 * (math.sin(math.pi * u) ^ 0.35)
            zOffset = baseArc + dropBump
        else
            zOffset = math.min(500.0, 10.0 + (distM * 0.50) + (distM * distM * 0.0030))
        end
    end
    local gravExtra = 0.0
    if distM > 100.0 then
        local tZero = 10000.0 / bulletSpeed
        gravExtra = math.max(0.0, 0.5 * 980.0 * (t * t - tZero * tZero))
    end
    pz = pz + gravExtra - zOffset

    if type(g_vipserver_ESPV3) == "function" then
        return g_vipserver_ESPV3(px, py, pz)
    end
    return {X = px, Y = py, Z = pz}
end

_G.AimTouch = function()
    local ok,err=pcall(function()
        if not _G.XthrlenConfig.AimTouchEnable then return end
        
        local player = GameplayData.GetPlayerCharacter()
        if not (slua and slua.isValid and slua.isValid(player)) then return end
        
        local pc = player:GetPlayerControllerSafety()
        if not (slua and slua.isValid and slua.isValid(pc)) then return end
        
        local isFiring = player.bIsWeaponFiring == true
        if not isFiring and player.WeaponManagerComponent then
            isFiring = player.WeaponManagerComponent.bIsWeaponFiring == true
        end
        local isADS = player.bIsGunADS
        -- Both supplied hip/scope modes require firing. Return before scanning,
        -- weapon classification, visibility checks or imports during idle play.
        if not isFiring then return end
        
        local weapon = player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
        if not weapon and type(player.GetCurrentShootWeapon) == "function" then
            weapon = player:GetCurrentShootWeapon()
        end
        
        if _G.LunarFeatures.Settings.MortarEnabled and weapon and weapon.MortarState==2 then return end
        local isShotgun = false
        local isSniper = false
        local isMortar = false
        local currentAmmo = 1
        
        if slua.isValid(weapon) then
            isShotgun, isSniper, isMortar = _G.Aye641ClassifyWeapon(weapon)
            
            if type(weapon.GetCurrentAmmo) == "function" then
                currentAmmo = weapon:GetCurrentAmmo()
            elseif weapon.ShootWeaponComponent and type(weapon.ShootWeaponComponent.GetCurrentAmmo) == "function" then
                currentAmmo = weapon.ShootWeaponComponent:GetCurrentAmmo()
            elseif weapon.CurrentAmmo ~= nil then
                currentAmmo = weapon.CurrentAmmo
            end
        end

        if _G.XthrlenState.IsAutoFiring then
            pcall(function()
                player.bIsWeaponFiring = false
                if type(player.SetIsWeaponFiring) == "function" then player:SetIsWeaponFiring(false) end
                if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then pc:SetIsWeaponFiring(false) end
                local wepMgr = player.WeaponManagerComponent
                if slua.isValid(wepMgr) then wepMgr.bIsWeaponFiring = false end
            end)
            _G.XthrlenState.IsAutoFiring = false
        end

        if isShotgun and currentAmmo <= 0 then return end

        local cond = 2
        local prioMode = 1
        local boneIdx = 1
        local speedVal = 100
        local fovVal = 30
        local maxDistMeters = 100
        local useVisCheck = false
        local igKnock = false
        local igBot = false
        local predVal = 0 

        if isMortar and _G.XthrlenConfig.AimTouchMortar then
            local isPlaced = false
            pcall(function()
                if weapon and weapon.MortarState == 2 then isPlaced = true end
            end)
            if not isPlaced then return end

            cond = 2 
            prioMode = 1  
            boneIdx = 4 
            speedVal = 100 
            fovVal = _G.XthrlenState.CustomTextData.AimTouchMortarFOV or 360 
            maxDistMeters = 2000 
            useVisCheck = false 
            igKnock = false
            igBot = false
            predVal = _G.XthrlenState.CustomTextData.AimTouchMortarPred or 0 
            
        elseif isShotgun and _G.XthrlenConfig.AimTouchSG then
            cond = _G.XthrlenState.CustomTextData.AimTouchSGCond or 1
            if _G.XthrlenConfig.AimTouchSGAutoFire then cond = 2 end
            if cond == 1 and not isFiring then return end
            prioMode = _G.XthrlenState.CustomTextData.AimTouchSGPrio or 1
            boneIdx = _G.XthrlenState.CustomTextData.AimTouchSGBone or 2
            speedVal = _G.XthrlenState.CustomTextData.AimTouchSGSpeed or 80
            fovVal = _G.XthrlenState.CustomTextData.AimTouchSGFOV or 40
            maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchSGDist or 30
            useVisCheck = _G.XthrlenConfig.AimTouchSGVisCheck
            igKnock = _G.XthrlenConfig.AimTouchSGIgKnock
            igBot = _G.XthrlenConfig.AimTouchSGIgBot
            
        elseif isADS then
            if isSniper and _G.XthrlenConfig.AimTouchScopeSniper then
                cond = _G.XthrlenState.CustomTextData.AimTouchSniperCond or 2
                if cond == 1 and not isFiring then return end
                prioMode = _G.XthrlenState.CustomTextData.AimTouchSniperPrio or 1
                boneIdx = _G.XthrlenState.CustomTextData.AimTouchSniperBone or 1
                speedVal = _G.XthrlenState.CustomTextData.AimTouchSniperSpeed or 30
                fovVal = _G.XthrlenState.CustomTextData.AimTouchSniperFOV or 20
                maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchSniperDist or 400
                useVisCheck = _G.XthrlenConfig.AimTouchSniperVisCheck
                igKnock = _G.XthrlenConfig.AimTouchSniperIgKnock
                igBot = _G.XthrlenConfig.AimTouchSniperIgBot
                predVal = _G.XthrlenState.CustomTextData.AimTouchSniperPred or 0
            elseif _G.XthrlenConfig.AimTouchScopeAll then
                cond = _G.XthrlenState.CustomTextData.AimTouchScopeCond or 1
                if cond == 1 and not isFiring then return end
                prioMode = _G.XthrlenState.CustomTextData.AimTouchScopePrio or 1
                boneIdx = 1
                speedVal = _G.XthrlenState.CustomTextData.AimTouchScopeSpeed or 100
                fovVal = _G.XthrlenState.CustomTextData.AimTouchScopeFOV or 30
                maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchScopeDist or 100
                useVisCheck = _G.XthrlenConfig.AimTouchScopeVisCheck
                igKnock = _G.XthrlenConfig.AimTouchScopeIgKnock
                igBot = _G.XthrlenConfig.AimTouchScopeIgBot
                predVal = _G.XthrlenState.CustomTextData.AimTouchScopePred or 0
            else
                return
            end
        else
            if not _G.XthrlenConfig.AimTouchHipfire then return end
            cond = _G.XthrlenState.CustomTextData.AimTouchHipCond or 1
            if cond == 1 and not isFiring then return end 
            prioMode = _G.XthrlenState.CustomTextData.AimTouchHipPrio or 1
            boneIdx = 1
            speedVal = _G.XthrlenState.CustomTextData.AimTouchHipSpeed or 100
            fovVal = _G.XthrlenState.CustomTextData.AimTouchHipFOV or 30
            maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchHipDist or 100
            useVisCheck = _G.XthrlenConfig.AimTouchHipVisCheck
            igKnock = _G.XthrlenConfig.AimTouchHipIgKnock
            igBot = _G.XthrlenConfig.AimTouchHipIgBot
        end

        local currentMaxDist = maxDistMeters * 100 
        local enemies = _G.GetEnemyTargetsFromActors(currentMaxDist)
        if not enemies or #enemies == 0 then return end
        
        if not AimV2 then pcall(function() AimV2 = import("Vector2D") end) end
        if not AimGameplayStatics then pcall(function() AimGameplayStatics = import("GameplayStatics") end) end
        if not AimMath then pcall(function() AimMath = import("KismetMathLibrary") end) end
        if not AimUI then pcall(function() AimUI = require("client.common.ui_util") end) end
        local FVector2D = AimV2
        local UGameplayStatics = AimGameplayStatics
        local KismetMathLibrary = AimMath
        if not FVector2D or not UGameplayStatics or not KismetMathLibrary then return end
        
        local camManager = UGameplayStatics.GetPlayerCameraManager(pc, 0)
        if not slua.isValid(camManager) then return end
        
        local camLoc = camManager:GetCameraLocation()
        if not camLoc then return end
        
        local ui_util = AimUI
        if not ui_util then return end
        
        local viewportSize = ui_util.GetViewportSize()
        if not viewportSize then return end
        
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local FOV_RADIUS = _G.LunarFeatures.CircleRadiusPixels(pc,"aim")
        
        local bestTarget = nil
        local bestVisPos = nil
        local bestScore = 99999999 
        
        local selected=_G.LunarFeatures.Settings.AimTarget
        boneIdx=selected==2 and 2 or (selected==3 and 5 or 1)
        local selBoneName=selected==2 and "spine_03" or (selected==3 and "calf_l" or "head")

        for i, target in ipairs(enemies) do
            repeat
            if not slua.isValid(target) then break end
            
            pcall(function()
                if slua.isValid(target.Mesh) then
                    target.Mesh.MeshComponentUpdateFlag = 0
                end
            end)
            
            if igKnock and target.HealthStatus == 1 then break end
            
            if igBot then
                local tIsBot = false
                if target.bIsAI == true or target.IsAI == true then tIsBot = true end
                local pState = target.PlayerState
                if slua.isValid(pState) and (pState.bIsABot or pState.bIsBot) then tIsBot = true end
                if tIsBot then break end
            end
            
            local tPos = nil
            if useVisCheck and _G.Aye641ResolveVisibleBone then
                local curTime = _G.LunarFeatures.Now()
                local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
                _G.AimTouchVisCache = _G.AimTouchVisCache or {}
                local entry = _G.AimTouchVisCache[tId]
                if not entry or curTime < entry.time or (curTime - entry.time) > 0.06 then
                    local visOk, visPt, visBone = _G.Aye641ResolveVisibleBone(pc, player, camLoc, target, selBoneName, boneIdx)
                    entry = { hidden = not visOk, pos = visPt, bone = visBone, time = curTime }
                    _G.AimTouchVisCache[tId] = entry
                end
                if entry.hidden or not entry.pos then break end
                if entry.bone and _G.Aye641GetBonePos then
                    local livePt = _G.Aye641GetBonePos(target, entry.bone, entry.bone == "head" and 1 or 2)
                    tPos = (livePt and (livePt.X ~= 0 or livePt.Y ~= 0 or livePt.Z ~= 0)) and livePt or entry.pos
                else
                    tPos = entry.pos
                end
            else
                tPos = target.GetBonePos and target:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
                if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                    if type(target.GetSocketLocation) == "function" then
                        tPos = target:GetSocketLocation(selBoneName)
                    end
                end
                if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                    if type(target.K2_GetActorLocation) == "function" then
                        tPos = target:K2_GetActorLocation()
                        if tPos then
                            if boneIdx == 1 then tPos.Z = tPos.Z + 70
                            elseif boneIdx == 2 then tPos.Z = tPos.Z + 40
                            elseif boneIdx == 3 then tPos.Z = tPos.Z + 20
                            elseif boneIdx == 5 then tPos.Z = tPos.Z - 60 end
                        end
                    end
                end
            end
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then break end
            
            local screen = FVector2D()
            local success,outScreen = pc:ProjectWorldLocationToScreen(tPos, screen, false)
            if outScreen then screen=outScreen end
            if not success or screen.X <= 0 or screen.Y <= 0 then break end
            
            local dx = screen.X - centerX
            local dy = screen.Y - centerY
            local distScreen = math.sqrt(dx*dx + dy*dy)
            
            if distScreen > FOV_RADIUS then break end
            
            local currentScore = distScreen
            if prioMode == 2 then currentScore = player:GetDistanceTo(target)
            elseif prioMode == 3 then currentScore = target.Health or 100
            elseif prioMode == 4 then 
                local hp = target.Health or 100
                local maxhp = target.HealthMax or 100
                if maxhp <= 0 then maxhp = 100 end
                currentScore = hp / maxhp
            end
            
            if currentScore < bestScore then
                bestScore = currentScore
                bestTarget = target
                bestVisPos = tPos
            end
            
            until true
        end
        
        local cache=_G.AimTouchVisCache
        local clock=_G.LunarFeatures.Now()
        if cache and (not _G.LunarFeatures.AimPruneDue or clock>=_G.LunarFeatures.AimPruneDue) then
            for key,entry in pairs(cache) do if clock<entry.time or clock-entry.time>1 then cache[key]=nil end end
            _G.LunarFeatures.AimPruneDue=clock+0.5
        end
        if not slua.isValid(bestTarget) then return end
        
        local finalBonePos = bestVisPos or (bestTarget.GetBonePos and bestTarget:GetBonePos(selBoneName, {X=0, Y=0, Z=0}))
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.GetSocketLocation) == "function" then
                finalBonePos = bestTarget:GetSocketLocation(selBoneName)
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.K2_GetActorLocation) == "function" then
                finalBonePos = bestTarget:K2_GetActorLocation()
                if finalBonePos then
                    if boneIdx == 1 then finalBonePos.Z = finalBonePos.Z + 70
                    elseif boneIdx == 2 then finalBonePos.Z = finalBonePos.Z + 40
                    elseif boneIdx == 3 then finalBonePos.Z = finalBonePos.Z + 20
                    elseif boneIdx == 5 then finalBonePos.Z = finalBonePos.Z - 60 end
                end
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then return end
        
        if not isMortar and _G.Aye641BallisticSolve then
            finalBonePos = _G.Aye641BallisticSolve(player, bestTarget, weapon, camLoc, finalBonePos, 1.0)
        end

        local rot = KismetMathLibrary.FindLookAtRotation(camLoc, finalBonePos)
        if not rot then return end
        
        local currentRot = pc:GetControlRotation()
        if not currentRot then return end

        if not isADS then
            _G.XthrlenState.offPitch = 0
            _G.XthrlenState.offYaw   = 0
        end

        local recPitch, recYaw = 0, 0
        if isADS or isFiring then
            local camRot = nil
            if type(camManager.GetCameraRotation) == "function" then
                camRot = camManager:GetCameraRotation()
            end
            if camRot then
                recYaw   = ((camRot.Yaw   - currentRot.Yaw   + 180) % 360) - 180
                recPitch = ((camRot.Pitch - currentRot.Pitch + 180) % 360) - 180
            end
        end
        local dPitch = ((rot.Pitch - currentRot.Pitch - recPitch + 180) % 360) - 180
        local dYaw   = ((rot.Yaw   - currentRot.Yaw   - recYaw   + 180) % 360) - 180
        if dPitch~=dPitch or dYaw~=dYaw or math.abs(dPitch)==math.huge or math.abs(dYaw)==math.huge then return end

        local now=_G.LunarFeatures.Now()
        local previous=_G.LunarFeatures.AimLastClock
        local dt=previous and math.max(0.001,math.min(0.05,now-previous)) or 0.011
        _G.LunarFeatures.AimLastClock=now
        local normalized=(_G.LunarFeatures.Clamp(speedVal,1,200,100)-1)/199.0
        local strength=0.015+0.985*(normalized*normalized)
        local alpha=math.min(1.0,1.0-(1.0-strength)^(dt/0.011))
        local maxTurnRate=15.0+3585.0*(normalized*normalized)

        _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0
        local pitchStep,yawStep=dPitch*alpha,dYaw*alpha
        local stepLength=math.sqrt(pitchStep*pitchStep+yawStep*yawStep)
        local stepLimit=maxTurnRate*dt
        if stepLength>stepLimit then
            local scale=stepLimit/stepLength
            pitchStep=pitchStep*scale;yawStep=yawStep*scale
        end
        local out={Pitch=currentRot.Pitch+pitchStep,Yaw=currentRot.Yaw+yawStep,Roll=0}

        out = clampAngles(out)
        pc:SetControlRotation(out, "AimTouch")
    end)
    if not ok then _G.LunarFeatures.Error("Aim",err) end
end



_G.LunarFeatures.Aim={Tick=_G.AimTouch}
end

    -- Kick off ESP rendering. Authorization is read dynamically from the
    -- first file's online verification (_G.LicenseValid) on every update.
    g_vipserver_ESPTick()
end
local premiumOk,premiumErr=pcall(InstallPremiumESP2AndAim)
_G.PremiumESP2AimInstalled=premiumOk
if not premiumOk then _G.PremiumESP2AimError=tostring(premiumErr) end
-- =============================================================

-- ============================================================
-- CREDIT TEXT WIDGET (REDMAGIX OFFICIAL)
-- ============================================================
local CreditTextWidget = nil
local RightTextWidget = nil

local function CreateCreditText()
  -- ---------- LEFT TEXT (TG) - RED STYLISH ----------
  if not (CreditTextWidget and slua.isValid(CreditTextWidget)) then
    pcall(function()
      local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock")
      if not txt or not slua.isValid(txt) then return end

      local hud = require("game_frontend_hud")
      if hud and hud.AddToContainer and UIContainers and UIContainers.Top then
        hud.AddToContainer(UIContainers.Top, txt, 9999)
      end

      -- Yahan brackets aur bullet change kiye hain jo game support karega
      txt:SetText("> TELEGRAM <  |  @aye641")
      txt:SetColorAndOpacity(FSlateColor(FLinearColor(1, 0, 0, 1)))  -- RED

      if txt.Font then
        local font = txt.Font
        font.Size = 10
        font.TypefaceFontName = "Bold"
        txt.Font = font
      end

      txt:SetShadowOffset(FVector2D(1, 1))
      txt:SetShadowColorAndOpacity(FLinearColor(0, 0, 0, 0.8))

      local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
      if WidgetLayoutLibrary then
        local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(txt)
        if slot then
          slot:SetAnchors(FAnchors(0, 1, 0, 1))       -- left-bottom
          slot:SetAlignment(FVector2D(0, 1))
          slot:SetPosition(FVector2D(25, -45))
          slot:SetSize(FVector2D(260, 30))            -- wide
        end
      end

      if UEnums and UEnums.ESlateVisibility then
        txt:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
      end

      CreditTextWidget = txt
    end)
  end

  -- ---------- RIGHT TEXT (LUA PAK) - GREEN ----------
  if not (RightTextWidget and slua.isValid(RightTextWidget)) then
    pcall(function()
      local txt2 = CGame:NewObjectFromPath("/Script/UMG.TextBlock")
      if not txt2 or not slua.isValid(txt2) then return end

      local hud = require("game_frontend_hud")
      if hud and hud.AddToContainer and UIContainers and UIContainers.Top then
        hud.AddToContainer(UIContainers.Top, txt2, 9999)
      end

      -- Isme [ ] pehle se theek dikh rahe the, isliye wahi rakha hai
      txt2:SetText("LikotarfCfg V4")
      txt2:SetColorAndOpacity(FSlateColor(FLinearColor(0.65, 0.2, 1, 1)))  -- PURPLE

      if txt2.Font then
        local font = txt2.Font
        font.Size = 8
        font.TypefaceFontName = "Bold"
        txt2.Font = font
      end

      local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
      if WidgetLayoutLibrary then
        local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(txt2)
        if slot then
          slot:SetAnchors(FAnchors(1, 1, 1, 1))       -- right-bottom
          slot:SetAlignment(FVector2D(1, 1))
          slot:SetPosition(FVector2D(-25, -45))
          slot:SetSize(FVector2D(220, 30))
        end
      end

      if UEnums and UEnums.ESlateVisibility then
        txt2:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
      end

      RightTextWidget = txt2
    end)
  end
end

pcall(CreateCreditText)

-- ============================================================
-- END CREDIT TEXT WIDGET
-- ============================================================


;(function()
local F={Enabled=false,Epoch=0,WasFighting=false,HasPlayed=false,Seen={},Busy=false,Sequence=0,Status="off"}
_G.Aye641FeedbackV4=F
local function module(name)
 local ok,v=pcall(require,name);if ok then return v end
end
local function member(object,key)
 if object==nil then return nil end
 local ok,v=pcall(function()return object[key]end);if ok then return v end
end
local function notify(text)
 if type(_G.Notify)=="function" then pcall(_G.Notify,text)end
end
local function later(seconds,fn)
 local t=module("common.time_ticker")
 if t and type(t.AddTimerOnce)=="function" then t.AddTimerOnce(seconds,fn);return true end
 return false
end
local function boolean(v)
 if v==true or v==1 or v=="true" then return true end
 if v==false or v==0 or v=="false" then return false end
end
local function field(params,key)
 for i=1,4 do
  local object=i==1 and params or i==2 and member(params,"ResultData") or i==3 and member(params,"BattleResultData") or member(params,"Data")
  local value=member(object,key);if value~=nil then return value end
 end
end
local function configName(config)
 if type(config)=="string" then return config end
 for _,key in ipairs({"Name","UIName","UIPath","Path","BlueprintPath","ClassPath"})do
  local v=member(config,key);if type(v)=="string"then return v end
 end
 for _,key in ipairs({"UI_Config_InGame","UI_Config","UIConfig","UI_Config_Lobby"})do
  local entries=member(_G.UIManager,key)
  if type(entries)=="table"then for name,value in pairs(entries)do if value==config then return tostring(name)end end end
 end
 return ""
end
local function resultInfo(name,params)
 local n=tostring(name):lower():gsub("[^a-z0-9]","")
 for _,word in ipairs({"preview","history","share","detail","guide","ranking","promotion","lookback","start","loading"})do if n:find(word,1,true)then return nil end end
 local confirmed=false
 for _,word in ipairs({"battleresult","matchresult","escapesettlement","metrosettlement","escaperesult","metroresult","fmoderesult","pveresult"})do if n:find(word,1,true)then confirmed=true;break end end
 -- A win flag on a non-result UI is never treated as a finished match.
 if not confirmed then return nil end
 local mode=tostring(field(params,"ModeName") or field(params,"GameModeName") or ""):lower()
 local metro=n:find("metro",1,true)or n:find("escape",1,true)or n:find("fmode",1,true)or mode:find("metro",1,true)or mode:find("escape",1,true)
 local win
 for _,key in ipairs({"IsEscapeSuccess","bEscapeSuccess","EscapeSuccess"})do
  local v=boolean(field(params,key));if v~=nil then metro=true;win=v;break end
 end
 if win==nil then
  local reason=tostring(field(params,"Reason")or field(params,"ResultReason")or ""):lower()
  if reason=="win"or reason=="victory"or reason=="success"then win=true
  elseif reason=="lose"or reason=="loss"or reason=="defeat"or reason=="failure"then win=false end
 end
 if win==nil then for _,key in ipairs({"IsWin","IsWinner","bWin","Win","ShowedWinLogo"})do local v=boolean(field(params,key));if v~=nil then win=v;break end end end
 if win==nil then local rank=tonumber(field(params,"TeamRank")or field(params,"TeamRanking"));if rank and rank>=1 then win=rank==1 end end
 local outcome=win==true and "Победа"or win==false and "Поражение"or "Исход не определён"
 if metro and win~=nil then outcome=outcome..(win and " — успешная эвакуация"or " — эвакуация не удалась")end
 return {Mode=metro and "Метро"or "Классика",Outcome=outcome,KnownOutcome=win~=nil}
end
F.ResultInfo=resultInfo
local function identity(params)
 for _,key in ipairs({"MatchID","MatchId","match_id","BattleID","BattleId","battle_id","GameID","GameId"})do local v=field(params,key);if v~=nil and tostring(v)~=""and tostring(v)~="0"then return "match:"..tostring(v)end end
 return "session:"..F.Epoch
end
local function escape(v)return (tostring(v):gsub("([^%w%-_%.~])",function(c)return string.format("%%%02X",string.byte(c))end))end
local function base64(data)
 local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";local out={}
 for i=1,#data,3 do
  local a,b,c=data:byte(i,i+2);local value=a*65536+(b or 0)*256+(c or 0)
  out[#out+1]=alphabet:sub(math.floor(value/262144)+1,math.floor(value/262144)+1)..alphabet:sub(math.floor(value/4096)%64+1,math.floor(value/4096)%64+1)..(b and alphabet:sub(math.floor(value/64)%64+1,math.floor(value/64)%64+1)or "=")..(c and alphabet:sub(value%64+1,value%64+1)or "=")
 end
 return table.concat(out)
end
local function remove(path)pcall(os.remove,path)end
local function readImage(path)
 if not io or type(io.open)~="function"then return nil end
 local f=io.open(path,"rb");if not f then return nil end
 local bytes=f:read(3145729);f:close()
 if type(bytes)~="string"or #bytes<16 or #bytes>3145728 then return nil end
 if bytes:sub(1,3)~=string.char(255,216,255)and bytes:sub(1,4)~=string.char(137,80,78,71)then return nil end
 return bytes
end
local function directory()
 local paths={};local ok,home=pcall(os.getenv,"HOME")
 if ok and home and home~=""then paths[#paths+1]=home.."/Documents/ShadowTrackerExtra/Saved/"end
 for _,name in ipairs({"com.tencent.ig","com.vng.pubgmobile","com.pubg.krmobile","com.rekoo.pubgm","com.pubg.imobile"})do paths[#paths+1]="/storage/emulated/0/Android/data/"..name.."/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/"end
 for _,path in ipairs(paths)do
  local file=io.open(path.."aye641_feedback_write_test.tmp","wb")
  if file then file:close();remove(path.."aye641_feedback_write_test.tmp");return path end
 end
end
local function send(path,image,info,manual)
 if not manual and not F.Enabled then remove(path);F.Busy=false;return end
 local device=_G.Aye641Presence and _G.Aye641Presence.id
 if not device then remove(path);F.Busy=false;notify("Скриншот не отправлен: устройство ещё не зарегистрировано.");return end
 local caption="SaveCfg V5 · @aye641\n"..(manual and "Игровой скриншот отправлен игроком"or "Результат матча")
 if info then caption=caption.."\nРежим: "..info.Mode.."\nРезультат: "..info.Outcome end
 local mm=module("client.module_framework.ModuleManager");local http=mm and mm.GetModule and mm.GetModule(mm.CommonModuleConfig.http_manager)
 if not http or type(http.Post)~="function"then remove(path);F.Busy=false;return end
 local body="build_id=savecfg-v5&build_key=akMLeQjZMkNHTFfahrzsm66wbvlnx9ngFB8RaNnfje8&device_id="..escape(device).."&consent="..(manual and "manual_action"or "match_opt_in").."&caption="..escape(caption).."&base64_image="..escape(base64(image))
 F.Status="sending"
 http:Post("https://aye641-savecfg-v4.dazzlingferret17.chatgpt.site/api/feedback",{["Content-Type"]="application/x-www-form-urlencoded",["User-Agent"]="Mozilla/5.0",["OAI-Sites-Authorization"]="Bearer HObOjVc4h2aKnthne5aYrM_Z3lncIKam42t8cL3ghCg"},body,nil,function(success,data)
  F.Busy=false;remove(path)
  local sent=success and type(data)=="string"and data:find('"status"%s*:%s*true')
  F.Status=sent and "sent"or "send_error";notify(sent and "Скриншот отправлен @aye641."or "Не удалось отправить скриншот @aye641.")
 end,20)
 later(22,function()if F.Busy then F.Busy=false;remove(path)end end)
end
function F.Capture(info,manual)
 if F.Busy or (not manual and not F.Enabled)then return end
 local ok,why=pcall(function()
  local maker=import("ScreenshotMaker")
  if not maker or type(maker.MakePictureByName)~="function"then error("capture_unavailable")end
  local folder=directory();if not folder then error("storage_unavailable")end
  F.Sequence=F.Sequence+1
  local path=folder.."aye641_feedback_"..tostring(os.time()).."_"..F.Sequence..".jpg"
  local ui=module("client.common.ui_util");local instance=ui and ui.GetGameInstance and ui.GetGameInstance()
  local tick=instance and instance.EnginePreTick
  if not tick or type(tick.Add)~="function"then error("capture_tick_unavailable")end
  F.Busy=true;F.Status="capturing"
  local captured=false;local handle
  handle=tick:Add(function()
   if captured then return end;captured=true
   if handle and type(tick.Remove)=="function"then pcall(tick.Remove,tick,handle)end
   if not manual and not F.Enabled then F.Busy=false;return end
   local success,value=pcall(maker.MakePictureByName,path,true)
   if not success then F.Busy=false;F.Status="capture_error";return end
   if type(value)=="string"and value:sub(1,#folder+16)==folder.."aye641_feedback_"then path=value end
   local attempts=0;local lastSize=0
   local function flush()
    if not manual and not F.Enabled then remove(path);F.Busy=false;return end
    attempts=attempts+1;local image=readImage(path);local stable=image and #image==lastSize;lastSize=image and #image or 0
    if image and stable then local sent=pcall(send,path,image,info,manual);if not sent then F.Busy=false;remove(path);F.Status="send_error"end
    elseif attempts<30 and later(0.2,flush)then return
    else F.Busy=false;remove(path);F.Status="capture_timeout";notify("Не удалось получить игровой скриншот.")end
   end
   later(0.2,flush)
  end)
  later(8,function()if not captured then captured=true;if handle and type(tick.Remove)=="function"then pcall(tick.Remove,tick,handle)end;F.Busy=false;F.Status="capture_timeout"end end)
 end)
 if not ok then F.Busy=false;F.Status=tostring(why);notify("Скриншот недоступен на этом устройстве.")end
end
function F.SetEnabled(value)
 F.Enabled=value==true or value==1;F.Status=F.Enabled and "enabled"or "off"
 notify(F.Enabled and "Включена отправка скриншотов результатов матчей @aye641. Можно выключить в меню."or "Отправка результатов @aye641 выключена.")
 return true
end
function F.Manual()
 notify("Отправка текущего игрового кадра @aye641.");F.Capture(nil,true);return true
end
function F.Observe(config,params)
 if not F.Enabled or not F.HasPlayed then return end
 local name=configName(config);local info=resultInfo(name,params);if not info then return end
 local key=identity(params);if F.Seen[key]or F.SessionScheduled==F.Epoch then return end
 local epoch=F.Epoch;F.SessionScheduled=epoch;F.Seen[key]="pending";F.Last={id=key,mode=info.Mode,outcome=info.Outcome,ui=name};F.Status="waiting_result"
 -- No immediate fallback: without a timer, nothing is captured early.
 if not later(2,function()
  if _G.Aye641FeedbackV4~=F or not F.Enabled or F.Epoch~=epoch then F.Seen[key]="cancelled";return end
  info=resultInfo(name,params)or info
  F.Seen[key]="captured";F.Last.mode=info.Mode;F.Last.outcome=info.Outcome
  F.Capture(info,false)
 end)then F.Seen[key]=nil;F.SessionScheduled=nil;F.Status="timer_unavailable"end
end
local pack=table.pack or function(...)return {n=select('#',...),...}end
local unpack=table.unpack or unpack
local function install()
 local manager=_G.UIManager
 if not manager or type(manager.ShowUI)~="function"or manager.__Aye641FeedbackV4Hook then return end
 if type(__Aye641RegisterShowUIObserver)=="function" and manager._Aye641UIFixHook then
  __Aye641RegisterShowUIObserver(function(cfg,param)
   local active=_G.Aye641FeedbackV4
   if active then pcall(active.Observe,cfg,param) end
  end)
  manager.__Aye641FeedbackV4Hook=true
  return
 end
 local original=manager.ShowUI
 manager.ShowUI=function(...)
  local args=pack(...);local result=pack(original(...));local shift=args[1]==manager and 1 or 0
  local active=_G.Aye641FeedbackV4
  if active then pcall(active.Observe,args[1+shift],args[2+shift])end
  return unpack(result,1,result.n)
 end
 manager.__Aye641FeedbackV4Hook=true
end
local function poll()
 if _G.Aye641FeedbackV4~=F then return end
 local ok,fighting=pcall(function()return GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()==true end)
 fighting=ok and fighting==true
 if fighting and not F.WasFighting then F.Epoch=F.Epoch+1;F.HasPlayed=true;F.Seen={};F.SessionScheduled=nil end
 F.WasFighting=fighting
 install();later(1,poll)
end
poll()
end)()


_G.Aye641SetHideBots=function(value)
 _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
 _G.g_vipserver_ESPOptions.HideBots = (value==true or value==1)
 g_vipserver_ShotESP.LastScanClock = -999
 if _G.LunarFeatures then
  if _G.LunarFeatures.Wall then
   _G.LunarFeatures.Wall.LastTick = -999
   _G.LunarFeatures.Wall.LastCleanup = -999
  end
  if type(_G.LunarFeatures.MarkDirty)=="function" then pcall(_G.LunarFeatures.MarkDirty, true) end
  if type(_G.LunarFeatures.Wake)=="function" then pcall(_G.LunarFeatures.Wake) end
  if type(_G.LunarFeatures.NotifyESPSettings)=="function" then pcall(_G.LunarFeatures.NotifyESPSettings) end
 end
 if type(_G.SaveModSettings)=="function" then pcall(_G.SaveModSettings) end
 return true
end
;(function()
local N={Settings={Unlock120FPS=false,FPSPingHUD=false,BoostFPS=false,RemoveFog=false,NoSmoke=false,NoRadiation=false,PurpleRadiation=false,PurpleAtmosphere=false,PurpleCrosshair=false,PurpleVignette=false,BlackSky=false,NoGrass=false,NoTrees=false,SmallCrosshair=false,NoRecoil=false}}
_G.Aye641NewFeatures=N
local S=N.Settings
local E={};N.Donor=E
local GD=require('GameLua.GameCore.Data.GameplayData')
E.PC=function()
 local ok,pc=pcall(function()return GD.GetPlayerController()end)
 if ok and pc then return pc end
 ok,pc=pcall(function()return slua_GameFrontendHUD:GetPlayerController()end);return ok and pc
end
local function valid(x)local ok,v=pcall(function()return x and slua.isValid(x)end)return ok and v end
local function call(x,n,...)
 if not x then return false end
 local ok,f=pcall(function()return x[n]end)
 if not ok or type(f)~="function"then return false end
 return pcall(f,x,...)
end
local function field(x,n)local ok,v=pcall(function()return x[n]end)if ok then return v end end
local function each(a)
 local out={};local ok,n=call(a,"Num")
 if ok and tonumber(n)then for i=0,n-1 do local yes,x=call(a,"Get",i)if yes then out[#out+1]=x end end
 else pcall(function()for _,x in pairs(a or{})do out[#out+1]=x end end)end
 return out
end
local V2=function(x,y)return import("Vector2D")(x,y)end
local function widget(kind,parent,x,y,w,h)
 local obj=CGame:NewObjectFromPath("/Script/UMG."..kind,parent);local slot=parent:AddChildToCanvas(obj)
 slot:SetAutoSize(false);slot:SetPosition(V2(x,y));slot:SetSize(V2(w,h));slot:SetZOrder(kind=="Border" and 0 or 10);return obj,slot
end
local originals=setmetatable({},{__mode="k"})
local spreadFields={"GameDeviationFactor","GameDeviationAccuracy","ShotGunHorizontalSpread","ShotGunVerticalSpread","DeviationMultiplier"}
local recoilFields={'RecoilKick','RecoilKickADS','AnimationKick','RecoilModifierStand','RecoilModifierCrouch','RecoilModifierProne','AccessoriesHRecoilFactor','AccessoriesVRecoilFactor'}
local shakeFields={'CameraShakeScale','AimCameraShakeScale','ShootCameraShakeScale','FireCameraShakeScale'}
local recoilInfoFields={'VerticalRecoilMin','VerticalRecoilMax','RecoilSpeedVertical','RecoilSpeedHorizontal','VerticalRecoveryMax'}


local function assign(object,key,value)
 local current=field(object,key)
 if current==value or(type(current)=='number'and type(value)=='number'and math.abs(current-value)<=math.max(1,math.abs(value))*0.000001)then return true end
 return pcall(function()object[key]=value end)
end
local function restoreRecord(object,r)
 for key,value in pairs(r)do
  if key~='__nested'then if assign(object,key,value)then r[key]=nil end end
 end
 for key,values in pairs(r.__nested or{})do
  local nested=field(object,key)
  if nested then
   local complete=true
   for k,v in pairs(values)do if not assign(nested,k,v)then complete=false end end
   pcall(function()object[key]=nested end)
   if complete then r.__nested[key]=nil end
  end
 end
 if r.__nested and not next(r.__nested)then r.__nested=nil end
end
function E.RestoreWeapons()
 for object,r in pairs(originals)do restoreRecord(object,r);if not next(r)then originals[object]=nil end end
end
function E.WeaponTick(player)
 -- Never mutate ShootWeaponEntity / RecoilInfo / Spread fields in memory (triggers 7-day ShootVerify bans).
 -- SmallCrosshair is purely visual in CrosshairTick; NoRecoil uses safe camera pitch compensation only while firing.
 E.RestoreWeapons()
 if not S.NoRecoil then
  E.WeaponStatus = 'Выкл'
  return
 end
 local isFiring = field(player, 'bIsWeaponFiring') == true
 if not isFiring then
  local wm = field(player, 'WeaponManagerComponent')
  if wm then isFiring = field(wm, 'bIsWeaponFiring') == true end
 end
 if not isFiring then
  E.WeaponStatus = 'Готово (ожидание выстрела)'
  return
 end
 local pc = E.PC()
 if valid(pc) then
  pcall(function()
   local rot = pc:GetControlRotation()
   if rot and type(rot.Pitch) == 'number' and type(rot.Yaw) == 'number' then
    local isADS = field(player, 'bIsGunADS') == true
    local pitchPull = isADS and 0.28 or 0.18
    local newPitch = rot.Pitch - pitchPull
    if newPitch > 180 then newPitch = newPitch - 360 end
    if newPitch < -75 then newPitch = -75 elseif newPitch > 75 then newPitch = 75 end
    pc:SetControlRotation({Pitch = newPitch, Yaw = rot.Yaw, Roll = 0})
   end
  end)
 end
 E.WeaponStatus = 'Компенсация камеры активна'
end
function E.CrosshairTick()
 local root=E.crosshair
 local ppm=_G.PlayerMapMarker
 local pc=E.PC();local wl=import("WidgetLayoutLibrary")
 local size=(pc and wl and wl.GetViewportSize) and wl.GetViewportSize(pc) or nil
 local scale=1;pcall(function()scale=tonumber(wl.GetViewportScale(pc))or 1 end)

 if S.SmallCrosshair and ppm and ppm.InitESPCanvas() and size then
  if not valid(root)or E.crosshairParent~=ppm.ESPCanvas then
   if valid(root)then root:RemoveFromParent()end
   root=widget("CanvasPanel",ppm.ESPCanvas,0,0,8,8);E.crosshair=root;E.crosshairParent=ppm.ESPCanvas
   root:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   for _,r in ipairs({{0,3,8,1},{3,0,1,8}})do
    local b=widget("Border",root,r[1],r[2],r[3],r[4]);b:SetBrushColor(import("LinearColor")(1,1,1,0.95));b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
  end
  root.Slot:SetPosition(V2(size.X/(2*scale)-4,size.Y/(2*scale)-4));root.Slot:SetZOrder(9400)
  root:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
 else
  if valid(root)then root:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end
 end

 local pRoot=E.purpleCrosshair
 if S.PurpleCrosshair and ppm and ppm.InitESPCanvas() and size then
  if not valid(pRoot)or E.purpleCrosshairParent~=ppm.ESPCanvas then
   if valid(pRoot)then pRoot:RemoveFromParent()end
   pRoot=widget("CanvasPanel",ppm.ESPCanvas,0,0,22,22);E.purpleCrosshair=pRoot;E.purpleCrosshairParent=ppm.ESPCanvas
   pRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   local neon=import("LinearColor")(0.76,0.22,1.0,0.96)
   local core=import("LinearColor")(0.94,0.75,1.0,1.0)
   for _,r in ipairs({{2,10,5,2},{15,10,5,2},{10,2,2,5},{10,15,2,5}})do
    local b=widget("Border",pRoot,r[1],r[2],r[3],r[4]);b:SetBrushColor(neon);b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
   local dot=widget("Border",pRoot,9.5,9.5,3,3);dot:SetBrushColor(core);dot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  end
  pRoot.Slot:SetPosition(V2(size.X/(2*scale)-11,size.Y/(2*scale)-11));pRoot.Slot:SetZOrder(9410)
  pRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
 else
  if valid(pRoot)then pRoot:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end
 end

 local vRoot=E.purpleVignette
 if S.PurpleVignette and ppm and ppm.InitESPCanvas() and size then
  local sw,sh=size.X/scale,size.Y/scale
  if not valid(vRoot)or E.purpleVignetteParent~=ppm.ESPCanvas or E.pvW~=sw or E.pvH~=sh then
   if valid(vRoot)then vRoot:RemoveFromParent()end
   vRoot=widget("CanvasPanel",ppm.ESPCanvas,0,0,sw,sh);E.purpleVignette=vRoot;E.purpleVignetteParent=ppm.ESPCanvas;E.pvW=sw;E.pvH=sh
   vRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   local glow=import("LinearColor")(0.65,0.14,1.0,0.45)
   local edge=import("LinearColor")(0.78,0.26,1.0,0.75)
   for _,r in ipairs({{0,0,sw,2,edge},{0,sh-2,sw,2,edge},{0,0,2,sh,edge},{sw-2,0,2,sh,edge},{2,2,sw-4,3,glow},{2,sh-5,sw-4,3,glow},{2,2,3,sh-4,glow},{sw-5,2,3,sh-4,glow}})do
    local b=widget("Border",vRoot,r[1],r[2],r[3],r[4]);b:SetBrushColor(r[5]);b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
  end
  vRoot.Slot:SetZOrder(9350)
  vRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
 else
  if valid(vRoot)then vRoot:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end
 end
end
local options={
 Unlock120FPS={{'t.MaxFPS',120,60},{'r.FrameRateLimit',120,60},{'r.Mobile.DesiredMaxFPS',120,60},{'r.EnableLowFPSRender',0,0}},
 RemoveFog={{'r.Fog',0,1},{'r.VolumetricFog',0,1},{'r.SkyAtmosphere',0,1}},
 BoostFPS={
  -- Resolution & Scaling (keep crisp native clarity)
  {'r.MobileContentScaleFactor',1.0,1.0},{'r.ScreenPercentage',100,100},
  -- Draw Distance, LOD & Culling
  {'r.ViewDistanceScale',0.80,1.0},{'r.SkeletalMeshLODBias',2,0},{'r.StaticMeshLODDistanceScale',1.6,1.0},
  {'r.HLOD',1,1},{'r.DetailMode',0,2},{'r.MipMapLODBias',1,0},
  -- Shadows & Lighting (heavy GPU savings)
  {'r.DynamicLights',0,1},{'r.ShadowQuality',0,3},{'r.Shadow.CSM.MaxCascades',0,2},
  {'r.Shadow.MaxResolution',64,1024},{'r.Shadow.DistanceScale',0,1},{'r.Shadow.CSMShadowReceivers',0,1},
  {'r.AllowLandscapeShadows',0,1},{'r.AllowPointLightCubemapShadows',0,1},
  {'r.LightFunctionQuality',0,1},{'r.LightShaftQuality',0,1},{'r.ContactShadows',0,1},
  {'r.Mobile.EnableStaticAndCSMShadowReceivers',0,1},{'r.Mobile.AllowDistanceFieldShadows',0,1},
  -- Post-Process & Shaders
  {'r.HZBOcclusion',0,1},{'r.BloomQuality',0,5},{'r.BloomKarisAverage',0,1},
  {'r.AmbientOcclusionLevels',0,1},{'r.LensFlareQuality',0,2},{'r.RefractionQuality',0,2},
  {'r.SceneColorFringeQuality',0,1},{'r.DepthOfFieldQuality',0,0},{'r.MotionBlurQuality',0,0},
  {'r.EnableSSSM',0,1},{'r.SubsurfaceScattering',0,1},{'r.SSS.Scale',0,1},
  {'r.DefaultFeature.AntiAliasing',0,0},{'r.PostProcessAAQuality',0,0},
  {'r.MaxAnisotropy',0,4},{'r.SSR.Quality',0,2},{'r.MaterialQualityLevel',0,1},
  {'r.ClearCoatNormal',0,1},{'r.SeparateTranslucency',0,1},{'r.TranslucencyLightingVolumeDim',1,64},
  {'r.Tonemapper.Sharpen',0,0},{'r.Tonemapper.GrainQuantization',0,1},{'r.Tonemapper.Quality',0,5},
  {'r.EyeAdaptationQuality',0,2},{'r.FastBlurThreshold',0,7},
  {'r.Mobile.DisableVertexFog',1,0},{'r.Mobile.AllowDitheredLODTransition',0,1},
  -- Particles & Decals
  {'r.EmitterSpawnRateScale',0.15,1.0},{'r.ParticleLODBias',2,0},{'r.ParticleLightQuality',0,2},
  {'fx.MaxCPUParticlesPerEmitter',35,1000},{'fx.MaxNiagaraCPUParticlesPerEmitter',25,1000},{'fx.Niagara.QualityLevel',0,2},
  {'r.DecalCullDistanceScale',0.1,1.0},{'r.DecalLifetimeScale',0.1,1.0},
  -- Frame Pacing, Threading, Streaming & GC (stutter elimination)
  {'r.OneFrameThreadLag',0,1},{'r.FinishCurrentFrame',0,0},{'r.GTSyncType',1,0},
  {'a.ParallelAnimEvaluation',1,1},{'a.ParallelAnimUpdate',1,1},{'r.ParallelTranslucency',1,1},
  {'r.Streaming.PoolSize',600,600},{'r.Streaming.LimitPoolSizeToVRAM',1,1},{'r.Streaming.FramesForFullUpdate',5,5},
  {'s.AsyncLoadingThreadEnabled',1,1},{'s.AsyncLoadingTimeLimit',8.0,5.0},{'s.LevelStreamingActorsUpdateTimeLimit',5.0,5.0},
  {'gc.TimeBetweenPurgingPendingKillObjects',30,60},{'gc.NumRetriesBeforeForcingGC',5,10}
 },
 NoSmoke={{'r.Fog',0,1},{'r.VolumetricFog',0,1}},
 NoRadiation={{'r.Fog',0,1},{'r.VolumetricFog',0,1},{'r.Tonemapper.GrainQuantization',0,1},{'r.SceneColorFringeQuality',0,1}},
 NoGrass={{'grass.DensityScale',0,1},{'grass.DiscardDataOnLoad',1,0}},
 NoTrees={{'foliage.DensityScale',0,1},{'r.Foliage.DensityScale',0,1},{'foliage.MinimumScreenSize',10000,0.0001},{'r.DisableTreeRender',1,0}},
 BlackSky={{'r.CylinderMaxDrawHeight',9999,0}},
}
local applied,original={},{}
local function console(name,value)
 local ok,graphics=pcall(require,'client.slua.logic.setting.logic_setting_graphics')
 local gi;if ok then pcall(function()gi=graphics.GetGameInstance()end)end
 local sent,result=call(gi,'ExecuteCMD',name,tostring(value))
 if sent and result~=false then return true end
 local yes,k=pcall(import,'KismetSystemLibrary')
 if not yes then return false end
 local success,answer=pcall(k.ExecuteConsoleCommand,slua.getWorld(),name..' '..tostring(value),E.PC())
 return success and answer~=false
end

local nextFpsAssert = 0
local nextBoostAssert = 0
function E.OptimizationTick()
 local changed=false
 local nowOpt = os.clock()
 if S.Unlock120FPS and (nowOpt >= nextFpsAssert or (nextFpsAssert - nowOpt) > 15.0) then
  nextFpsAssert = nowOpt + 10.0
  pcall(console, 't.MaxFPS', 120)
  pcall(console, 'r.FrameRateLimit', 120)
  pcall(console, 'r.Mobile.DesiredMaxFPS', 120)
  pcall(console, 'r.EnableLowFPSRender', 0)
  pcall(function()
   local ls = package.loaded['client.slua.logic.setting.logic_setting_graphics'] or require('client.slua.logic.setting.logic_setting_graphics')
   if type(ls) == 'table' then
    if type(ls.GetMaxFPS) == 'function' then ls.GetMaxFPS = function() return 120 end end
    if type(ls.GetMaxFPSLevel) == 'function' then ls.GetMaxFPSLevel = function() return 120 end end
    if type(ls.GetMaxFPSForQuality) == 'function' then ls.GetMaxFPSForQuality = function() return 120 end end
    if type(ls.GetRealSceneFPSLevel) == 'function' then ls.GetRealSceneFPSLevel = function() return 120 end end
    if type(ls.GetCurrentMaxFPS) == 'function' then ls.GetCurrentMaxFPS = function() return 120 end end
    if type(ls.IsDownClockingDevice) == 'function' then ls.IsDownClockingDevice = function() return false end end
    if type(ls.GetDeviceFPSHDR) == 'function' then ls.GetDeviceFPSHDR = function() return 120 end end
    if type(ls.GetDeviceFPSHigh) == 'function' then ls.GetDeviceFPSHigh = function() return 120 end end
    if type(ls.GetDeviceFPSLow) == 'function' then ls.GetDeviceFPSLow = function() return 120 end end
    if type(ls.SetFPS) == 'function' then pcall(ls.SetFPS, 120) end
   end
  end)
  -- Full 120 FPS selection unlock (GraphicSettingDB + GraphicHelperUtil + GSC_FPS + Setting_GraphicsNew_UIBP + GSC_FPSFT)
  pcall(function()
   local function patchFpsTable(tbl)
    if type(tbl) ~= 'table' or tbl.__aye120Patched then return end
    tbl.__aye120Patched = true
    for _, fnName in ipairs({'GetMaxFPSLevel','GetMaxFPSForQuality','GetRealSceneFPSLevel','GetCurrentMaxFPS','GetDeviceFPSHDR','GetDeviceFPSHigh','GetDeviceFPSLow'}) do
     if type(tbl[fnName]) == 'function' then tbl[fnName] = function() return 120 end end
    end
    for _, fnName in ipairs({'IsSupportFPS','CheckFPSSupport','CheckQualityAndFPS','GetCanSelectFPS','IsFPSSupport'}) do
     if type(tbl[fnName]) == 'function' then tbl[fnName] = function() return true end end
    end
    if type(tbl.IsDownClockingDevice) == 'function' then tbl.IsDownClockingDevice = function() return false end end
   end
   local db = package.loaded['client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB'] or require('client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB')
   if type(db) == 'table' then
    patchFpsTable(db)
    if type(db.RealSupportFPS) == 'table' then
     db.RealSupportFPS[30] = true; db.RealSupportFPS[40] = true; db.RealSupportFPS[60] = true; db.RealSupportFPS[90] = true; db.RealSupportFPS[120] = true
    end
    db.SelectedFPS = 120
   end
   local helper = package.loaded['client.slua.umg.NewSetting.GraphicsNew.GraphicHelperUtil'] or require('client.slua.umg.NewSetting.GraphicsNew.GraphicHelperUtil')
   patchFpsTable(helper)
   local uiBP = package.loaded['client.slua.umg.NewSetting.GraphicsNew.Setting_GraphicsNew_UIBP'] or package.loaded['Setting_GraphicsNew_UIBP']
   patchFpsTable(uiBP)
   local gsc = package.loaded['client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS'] or require('client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS')
   if type(gsc) == 'table' then
    local impl = rawget(gsc, '__inner_impl') or gsc
    if not impl.__aye120Patched then
     patchFpsTable(impl)
     if type(impl.InitRealSupportFPS) == 'function' then
      local origInit = impl.InitRealSupportFPS
      impl.InitRealSupportFPS = function(self, ...)
       pcall(origInit, self, ...)
       pcall(function()
        if type(self) == 'table' then
         if type(self.RealSupportFPS) == 'table' then
          self.RealSupportFPS[60] = true; self.RealSupportFPS[90] = true; self.RealSupportFPS[120] = true
         end
         if self.Canvas_Panel_UnClickable and self.Canvas_Panel_UnClickable.SetVisibility and UEnums and UEnums.ESlateVisibility then
          self.Canvas_Panel_UnClickable:SetVisibility(UEnums.ESlateVisibility.Collapsed)
         end
         if self.SetIsEnabled then self:SetIsEnabled(true) end
        end
       end)
      end
     end
    end
    pcall(function()
     if impl.Canvas_Panel_UnClickable and impl.Canvas_Panel_UnClickable.SetVisibility and UEnums and UEnums.ESlateVisibility then
      impl.Canvas_Panel_UnClickable:SetVisibility(UEnums.ESlateVisibility.Collapsed)
     end
    end)
    if type(impl.SetFPS) == 'function' then pcall(impl.SetFPS, impl, 120) end
    if type(impl.UpdateSelectedFPSState) == 'function' then pcall(impl.UpdateSelectedFPSState, impl, 120) end
   end
   local ft = package.loaded['client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT'] or require('client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT')
   if type(ft) == 'table' then
    local impl = rawget(ft, '__inner_impl') or ft
    if type(impl.InitFPSFTSwitch) == 'function' then pcall(impl.InitFPSFTSwitch, impl, true) end
    if type(impl.InitFPSFTValue165) == 'function' then pcall(impl.InitFPSFTValue165, impl, 120) end
    if type(impl.ShowOrHide) == 'function' then pcall(impl.ShowOrHide, impl, true) end
   end
  end)
 end
 for key,commands in pairs(options)do
  local wanted=S[key]==true
  if wanted~=(applied[key]==true)then
   changed=true;local worked=0
   local ok,k=pcall(import,'KismetSystemLibrary')
   for _,command in ipairs(commands)do
    local name,value=command[1],command[2]
    if wanted and original[name]==nil then
     local yes,n=pcall(function()return k.GetConsoleVariableFloatValue(name)end)
     if not yes or type(n)~='number'then yes,n=pcall(function()return k.GetConsoleVariableIntValue(name)end)end
     if yes and type(n)=='number'and n==n and math.abs(n)<1e12 then original[name]=n end
    end
    local target
    if wanted then
     target=value
    else
     if key=='BoostFPS' and (name=='r.DefaultFeature.AntiAliasing' or name=='r.PostProcessAAQuality' or name=='r.DepthOfFieldQuality' or name=='r.MotionBlurQuality' or name=='r.MobileContentScaleFactor' or name=='r.ScreenPercentage') then
      target=command[3]
     else
      target=original[name] or command[3]
     end
    end
    if target~=nil then
     local sent=console(name,target)
     if sent then worked=worked+1;if not wanted then original[name]=nil end end
    end
   end
   if worked==#commands then applied[key]=wanted end
   E.OptimizationStatus=worked>0 and'Команды отправлены; сравните изображение и FPS' or'Команды недоступны в этой версии игры'
  end
 end
 if S.BoostFPS and (nowOpt >= nextBoostAssert or (nextBoostAssert - nowOpt) > 8.0) then
  nextBoostAssert = nowOpt + 4.0
  local okK, kLib = pcall(import, 'KismetSystemLibrary')
  for _,command in ipairs(options.BoostFPS) do
   local cName, cVal = command[1], command[2]
   local needSend = true
   if okK and kLib then
    local okGet, curVal = pcall(function() return kLib.GetConsoleVariableFloatValue(cName) end)
    if not okGet or type(curVal) ~= 'number' then
     okGet, curVal = pcall(function() return kLib.GetConsoleVariableIntValue(cName) end)
    end
    if okGet and type(curVal) == 'number' and curVal == curVal and math.abs(curVal - cVal) < 0.001 then
     needSend = false
    end
   end
   if needSend then
    pcall(console, cName, cVal)
   end
  end
  pcall(collectgarbage, 'step', 64)
 end
 local label=_G.Aye641OptimizationStatusLabel
 if valid(label)and(changed or E.optimizationLabel~=label)then call(label,'SetText',E.OptimizationStatus or'Все настройки выключены');E.optimizationLabel=label end
end
-- Requested scene effects use the same reversible native visibility APIs as
-- the donor's radiation/sky features. No game classes or input are replaced.
local savedActors=setmetatable({},{__mode='k'})
local sceneQueue,sceneCursor,nextSceneScan=nil,1,0
local function flagsForName(name)
 name=tostring(name):lower()
 local isSmoke = name:find('smokegrenade',1,true)or name:find('smoke_grenade',1,true)or name:find('grenade_smoke',1,true)
  or name:find('smokefield',1,true)or name:find('smokearea',1,true)or name:find('smokebomb',1,true)
  or name:find('radsmoke',1,true)or name:find('gascloud',1,true)or name:find('heightfog',1,true)or name:find('exponentialheightfog',1,true)
 local isRad = name:find('radiation',1,true)or name:find('radioactive',1,true)or name:find('radiantfog',1,true)
  or name:find('radzone',1,true)or name:find('rad_zone',1,true)or name:find('radarea',1,true)or name:find('radfog',1,true)
  or name:find('poisonzone',1,true)or name:find('toxic',1,true)or name:find('deadzone',1,true)
  or name:find('infection',1,true)or name:find('miasma',1,true)or name:find('fogvolume',1,true)
  or name:find('postprocess',1,true)
 return {
  NoSmoke=isSmoke,
  NoRadiation=isRad,
  BlackSky=name:find('sky_sphere',1,true)or name:find('skysphere',1,true)or name:find('skydome',1,true)or name:find('skyatmosphere',1,true)or name:find('bp_skybox',1,true),
  NoTrees=name:find('bp_tree',1,true)or name:find('tree_',1,true)or name:find('_tree',1,true),
 }
end
N.MatchActor=flagsForName
local function restoreActor(actor,r)
 if valid(actor)then
  if r.actorHidden~=nil then call(actor,'SetActorHiddenInGame',r.actorHidden)end
  if r.component and valid(r.component)then call(r.component,'SetVisibility',r.visible,true);call(r.component,'SetHiddenInGame',r.hidden,true)end
 end
 savedActors[actor]=nil
end
local nextFastRadScan = 0
function N.SceneTick()
 local now=os.clock()
 local lpOk, lp = pcall(function() return GD and GD.GetPlayerCharacter and GD.GetPlayerCharacter() end)
 if not lpOk or not valid(lp) then sceneQueue=nil; return end
 for actor,r in pairs(savedActors)do
  local keep=false;for key in pairs(r.flags)do if S[key]then keep=true;break end end
  if not keep then restoreActor(actor,r)end
 end
 if S.PurpleAtmosphere and now >= (N._nextAtmos or 0) then
  N._nextAtmos = now + 2.5
  pcall(function()
   local gs = N._cachedGS or import('GameplayStatics'); N._cachedGS = gs
   local w = slua and slua.getWorld and slua.getWorld()
   local cls = N._cachedPPV or import('PostProcessVolume'); N._cachedPPV = cls
   if gs and w and cls then
    local out = slua.Array(UEnums.EPropertyClass.Object, cls)
    local res = gs.GetAllActorsOfClass(w, cls, out)
    local list = each((type(res)=='table' or type(res)=='userdata') and res or out)
    local tint = import('LinearColor')(0.86, 0.68, 1.0, 1.0)
    N._savedAtmos = N._savedAtmos or {}
    for _, a in ipairs(list) do
     if valid(a) and a.Settings then
      if not N._savedAtmos[a] then
       N._savedAtmos[a] = { ov = a.Settings.bOverride_SceneColorTint, col = a.Settings.SceneColorTint }
      end
      a.Settings.bOverride_SceneColorTint = true
      a.Settings.SceneColorTint = tint
     end
    end
   end
  end)
 end
 if not(S.NoSmoke or S.NoRadiation or S.PurpleRadiation or S.BlackSky or S.NoTrees)then sceneQueue=nil;return end
 if S.PurpleRadiation and not S.NoRadiation and now >= nextFastRadScan then
  nextFastRadScan = now + 2.5
  pcall(function()
   local gs = N._cachedGS or import('GameplayStatics'); N._cachedGS = gs
   local w = slua and slua.getWorld and slua.getWorld()
   if not (gs and w) then return end
   N._cachedClsMap = N._cachedClsMap or {}
   for _, clsName in ipairs({'ExponentialHeightFog', 'PostProcessVolume'}) do
    pcall(function()
     local cls = N._cachedClsMap[clsName] or import(clsName); N._cachedClsMap[clsName] = cls
     if cls then
      local out = slua.Array(UEnums.EPropertyClass.Object, cls)
      local res = gs.GetAllActorsOfClass(w, cls, out)
      local list = each((type(res)=='table' or type(res)=='userdata') and res or out)
      for _, a in ipairs(list) do
       if valid(a) and _G.Aye641TintRadiationActor then _G.Aye641TintRadiationActor(a) end
      end
     end
    end)
   end
  end)
 end
 if not(S.NoSmoke or S.NoRadiation or S.BlackSky or S.NoTrees) then sceneQueue=nil;return end
 if not sceneQueue or sceneCursor>#sceneQueue then
  if now<nextSceneScan then return end;nextSceneScan=now+15
  local ok,objects=pcall(function()
   local cls=N._cachedActorCls or import('Actor'); N._cachedActorCls=cls
   local gs=N._cachedGS or import('GameplayStatics'); N._cachedGS=gs
   local out=slua.Array(UEnums.EPropertyClass.Object,cls)
   local result=gs.GetAllActorsOfClass(slua.getWorld(),cls,out)
   return(type(result)=='table'or type(result)=='userdata')and result or out
  end)
  if not ok then N.LastSceneError='API объектов окружения недоступен';return end
  sceneQueue=each(objects);sceneCursor=1
 end
 local stop=math.min(#sceneQueue,sceneCursor+23)
 for i=sceneCursor,stop do
  local actor=sceneQueue[i];local ok,name=call(actor,'GetName')
  if ok and valid(actor)then
   local matches=flagsForName(name)
   local lname = tostring(name):lower()
   local isRadLike = matches.NoRadiation or lname:find('exponentialheightfog',1,true) or lname:find('heightfog',1,true)
   if S.PurpleRadiation and not S.NoRadiation and isRadLike then
    pcall(function()
     if _G.Aye641TintRadiationActor then _G.Aye641TintRadiationActor(actor) end
    end)
   else
    local flags={}
    for key,matched in pairs(matches)do if matched and S[key]then flags[key]=true end end
    if next(flags)then
     local record=savedActors[actor]
     if not record then
      local component=field(actor,'RootComponent');local yes,visible=call(component,'IsVisible')
      local hidden=field(actor,'bHidden');if type(hidden)~='boolean'then hidden=false end
      record={actorHidden=hidden,component=component,visible=not yes or visible,hidden=field(component,'bHiddenInGame')==true,flags=flags};savedActors[actor]=record
     else record.flags=flags end
     if S.NoRadiation and matches.NoRadiation then
      pcall(function() if actor.bEnabled ~= nil then actor.bEnabled = false end end)
      if valid(record.component) then call(record.component,'SetVisibility',false,true);call(record.component,'SetHiddenInGame',true,true) end
      call(actor,'SetActorHiddenInGame',true)
     else
      if valid(record.component) then call(record.component,'SetVisibility',false,true);call(record.component,'SetHiddenInGame',true,true) end
      call(actor,'SetActorHiddenInGame',true)
     end
    end
   end
  end
 end
 sceneCursor=stop+1
end
function N.Set(key,value)
 if S[key]==nil then return false end
 S[key]=value==true or value==1;nextSceneScan=0;sceneQueue=nil
 if key=='Unlock120FPS'or key=='BoostFPS'or key=='RemoveFog'or key=='NoSmoke'or key=='NoRadiation'or key=='NoGrass'or key=='NoTrees'or key=='BlackSky'then pcall(E.OptimizationTick)end
 if key=='PurpleRadiation' and S.PurpleRadiation and S.NoRadiation then S.NoRadiation=false; pcall(E.OptimizationTick) end
 if key=='PurpleRadiation' and not S.PurpleRadiation and type(_G.Aye641RestoreRadiationTint)=='function' then pcall(_G.Aye641RestoreRadiationTint) end
 if key=='FPSPingHUD' and not S.FPSPingHUD and _G.__Aye641FPSWidget then pcall(function() _G.__Aye641FPSWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) end
 if key=='NoRecoil'or key=='SmallCrosshair'then
  local ok,pawn=pcall(function()return GD.GetPlayerCharacter()end)
  if not ok or not valid(pawn)then local got,value=call(E.PC(),'GetPlayerCharacterSafety');pawn=got and value end
  if valid(pawn)then pcall(E.WeaponTick,pawn)end
 end
 if key=='NoRecoil'and not S.NoRecoil then pcall(E.RestoreWeapons)end
 if key=='SmallCrosshair'or key=='PurpleCrosshair'or key=='PurpleVignette'then pcall(E.CrosshairTick)end
 if key=='PurpleAtmosphere' and not S.PurpleAtmosphere and N._savedAtmos then
  pcall(function()
   for a, sv in pairs(N._savedAtmos) do
    if valid(a) and a.Settings then
     a.Settings.bOverride_SceneColorTint = (sv.ov == true)
     if sv.col ~= nil then a.Settings.SceneColorTint = sv.col end
    end
   end
  end)
  N._savedAtmos = nil
 end
 pcall(N.SceneTick)
 return true
end
function N.Stop()
 for key in pairs(S)do S[key]=false end
 pcall(E.RestoreWeapons);pcall(E.OptimizationTick);pcall(E.CrosshairTick)
 for actor,r in pairs(savedActors)do restoreActor(actor,r)end
 sceneQueue=nil
end
local function step()
 if _G.Aye641NewFeatures~=N then return end
 local ok,pawn=pcall(function()return GD.GetPlayerCharacter()end)
 if not ok or not valid(pawn)then local got,value=call(E.PC(),'GetPlayerCharacterSafety');pawn=got and value end
 local function checked(stage,fn,...)
  local yes,why=pcall(fn,...);if not yes then N.LastError=stage..': '..tostring(why)end
 end
 checked('Графика',E.OptimizationTick)
 if S.FPSPingHUD and type(_G.Aye641TickFPSHUD)=='function' then checked('FPSHUD',_G.Aye641TickFPSHUD) end
 if valid(pawn)then checked('Оружие',E.WeaponTick,pawn);checked('Прицел',E.CrosshairTick);checked('Окружение',N.SceneTick)else checked('Восстановление',E.RestoreWeapons)end
 local anyActive = S.Unlock120FPS or S.FPSPingHUD or S.BoostFPS or S.RemoveFog or S.NoSmoke or S.NoRadiation or S.PurpleRadiation or S.PurpleAtmosphere or S.PurpleCrosshair or S.PurpleVignette or S.BlackSky or S.NoGrass or S.NoTrees or S.SmallCrosshair or S.NoRecoil
 local t=require('common.time_ticker');if t and t.AddTimerOnce then t.AddTimerOnce(anyActive and .1 or .5,step)end
end
step()
-- SKINMODE Extras: Floating FPS HUD (UIContainers.Top), Purple Radiation, Collection Hall, Special Garage
local fpsSmooth, fpsDisplay = 60.0, 60
_G.Aye641TickFPSHUD = function()
 local dt = nil
 pcall(function()
  local gs = import('GameplayStatics')
  local w = slua and slua.getWorld and slua.getWorld()
  if gs and gs.GetWorldDeltaSeconds and w then
   dt = tonumber(gs.GetWorldDeltaSeconds(w))
  end
 end)
 if dt and dt > 0.001 and dt < 1.0 then
  local instFps = math.min(240, math.max(1, 1.0 / dt))
  fpsSmooth = fpsSmooth * 0.75 + instFps * 0.25
  fpsDisplay = math.floor(fpsSmooth + 0.5)
 end
 local w = _G.__Aye641FPSWidget
 if not (w and slua and slua.isValid and slua.isValid(w)) then
  pcall(function()
   local txt = CGame:NewObjectFromPath('/Script/UMG.TextBlock')
   if not txt or not (slua and slua.isValid and slua.isValid(txt)) then return end
   local hud = require('game_frontend_hud')
   if hud and hud.AddToContainer and UIContainers and UIContainers.Top then
    hud.AddToContainer(UIContainers.Top, txt, 9999)
   else
    local okCanvas, canvas = pcall(g_vipserver_ESPGetCanvas)
    if okCanvas and valid(canvas) then canvas:AddChildToCanvas(txt) end
   end
   pcall(function()
    if FSlateColor and FLinearColor then
     txt:SetColorAndOpacity(FSlateColor(FLinearColor(0.70, 0.25, 1.0, 1.0)))
    elseif LinearColor then
     txt:SetColorAndOpacity(LinearColor(0.70, 0.25, 1.0, 1.0))
    end
   end)
   if txt.Font then
    pcall(function()
     local f = txt.Font
     f.Size = 11
     f.TypefaceFontName = 'Bold'
     txt.Font = f
    end)
   end
   pcall(function()
    if txt.SetShadowOffset and FVector2D then txt:SetShadowOffset(FVector2D(1, 1)) end
    if txt.SetShadowColorAndOpacity and FLinearColor then txt:SetShadowColorAndOpacity(FLinearColor(0, 0, 0, 0.85)) end
   end)
   local WL = import('WidgetLayoutLibrary')
   if WL and WL.SlotAsCanvasSlot then
    local slot = WL.SlotAsCanvasSlot(txt)
    if slot then
     if FAnchors then slot:SetAnchors(FAnchors(0, 0, 0, 0)) end
     if FVector2D then
      slot:SetAlignment(FVector2D(0, 0))
      slot:SetPosition(FVector2D(25, 22))
      slot:SetSize(FVector2D(220, 30))
     end
    end
   end
   if UEnums and UEnums.ESlateVisibility then
    txt:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
   _G.__Aye641FPSWidget = txt
   w = txt
  end)
 end
 if w and slua and slua.isValid and slua.isValid(w) then
  pcall(function()
   if UEnums and UEnums.ESlateVisibility then
    w:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
   w:SetText('@aye641 | FPS: ' .. tostring(fpsDisplay))
  end)
 end
end

local tintedRadActors = setmetatable({}, {__mode='k'})
local savedRadProps = setmetatable({}, {__mode='k'})
_G.Aye641TintRadiationActor = function(actor)
 if not valid(actor) or tintedRadActors[actor] then return end
 local okTint = pcall(function()
  local LC = _G.FLinearColor
  if not LC then pcall(function() LC = import('LinearColor') end) end
  local FV = _G.FVector
  if not FV then pcall(function() FV = import('Vector') end) end
  if not LC then return end
  local purple = LC(0.65, 0.12, 1.0, 1.0)
  local fogPurple = LC(0.55, 0.08, 0.95, 1.0)
  local tintPP = LC(0.82, 0.45, 1.0, 1.0)
  local pVec = FV and FV(0.65, 0.12, 1.0) or nil
  local comps = nil
  pcall(function()
   local acCls = import('ActorComponent')
   if actor.K2_GetComponentsByClass and acCls then comps = actor:K2_GetComponentsByClass(acCls) end
  end)
  local list = comps and each(comps) or {}
  local root = field(actor, 'RootComponent')
  if valid(root) then list[#list+1] = root end
  for _, c in ipairs(list) do
   if valid(c) then
    pcall(function()
     if c.FogInscatteringColor ~= nil and not savedRadProps[c] then
      savedRadProps[c] = { fogColor = c.FogInscatteringColor }
     end
     if c.SetFogInscatteringColor then c:SetFogInscatteringColor(fogPurple) end
     if c.FogInscatteringColor ~= nil then c.FogInscatteringColor = fogPurple end
     if c.SetDirectionalInscatteringColor then c:SetDirectionalInscatteringColor(fogPurple) end
     if c.SetLightColor then c:SetLightColor(purple, true) end
     if c.SetColorParameter then
      c:SetColorParameter('Color', purple)
      c:SetColorParameter('TintColor', purple)
      c:SetColorParameter('ParticleColor', purple)
     end
     if pVec and c.SetVectorParameterValueOnMaterials then
      c:SetVectorParameterValueOnMaterials('Color', pVec)
      c:SetVectorParameterValueOnMaterials('TintColor', pVec)
      c:SetVectorParameterValueOnMaterials('BaseColor', pVec)
      c:SetVectorParameterValueOnMaterials('EmissiveColor', pVec)
     end
     if c.GetNumMaterials and c.CreateAndSetMaterialInstanceDynamic then
      local nMat = tonumber(c:GetNumMaterials()) or 0
      for mi = 0, math.min(nMat - 1, 8) do
       local mid = c:CreateAndSetMaterialInstanceDynamic(mi)
       if valid(mid) and mid.SetVectorParameterValue then
        mid:SetVectorParameterValue('Color', purple)
        mid:SetVectorParameterValue('TintColor', purple)
        mid:SetVectorParameterValue('BaseColor', purple)
        mid:SetVectorParameterValue('EmissiveColor', purple)
        mid:SetVectorParameterValue('FogColor', fogPurple)
       end
      end
     end
     if c.Settings then
      pcall(function()
       if not savedRadProps[c] then
        savedRadProps[c] = { pp = true, ov = c.Settings.bOverride_SceneColorTint, col = c.Settings.SceneColorTint }
       end
       c.Settings.bOverride_SceneColorTint = true
       c.Settings.SceneColorTint = tintPP
      end)
     end
    end)
   end
  end
  if actor.Settings then
   pcall(function()
    if not savedRadProps[actor] then
     savedRadProps[actor] = { pp = true, ov = actor.Settings.bOverride_SceneColorTint, col = actor.Settings.SceneColorTint }
    end
    actor.Settings.bOverride_SceneColorTint = true
    actor.Settings.SceneColorTint = tintPP
   end)
  end
  tintedRadActors[actor] = true
 end)
 if not okTint then tintedRadActors[actor] = nil end
end

_G.Aye641RestoreRadiationTint = function()
 for obj, st in pairs(savedRadProps) do
  if valid(obj) then
   pcall(function()
    if st.fogColor ~= nil then
     if obj.SetFogInscatteringColor then obj:SetFogInscatteringColor(st.fogColor) end
     if obj.FogInscatteringColor ~= nil then obj.FogInscatteringColor = st.fogColor end
    end
    if st.pp and obj.Settings then
     obj.Settings.bOverride_SceneColorTint = st.ov == true
     if st.col ~= nil then obj.Settings.SceneColorTint = st.col end
    end
   end)
  end
 end
 savedRadProps = setmetatable({}, {__mode='k'})
 tintedRadActors = setmetatable({}, {__mode='k'})
 nextFastRadScan = 0
end

_G.Aye641InstallCollectionHall = function()
 if _G.__Aye641CollectionHallDone then return end
 pcall(function()
  local ch = require('GameLua.Mod.PlanCH.Client.SubSystem.HallData.PlanCH_SkinSlotUnlock_Config')
  if type(ch) == 'table' then
   ch.IsSlotUnlock = function() return true end
   ch.CheckSlotTypeIsUCUnlock = function() return false end
   ch.GetSlotIsUnlockedByCollectHallLevel = function() return true end
   ch.GetUnlockSlotCount = function() return 99 end
  end
  for _, modName in ipairs({'GameLua.Mod.PlanCH.Client.SubSystem.HallData.PlanCH_HallData', 'client.slua.logic.lobby.CollectionHall.logic_collection_hall'}) do
   local ok, m = pcall(require, modName)
   if ok and type(m) == 'table' then
    if m.HasUnlockSpecialEffect then m.HasUnlockSpecialEffect = function() return true end end
    if m.IsSlotUnlock then m.IsSlotUnlock = function() return true end end
   end
  end
 end)
 _G.__Aye641CollectionHallDone = true
end

_G.Aye641InstallSpecialGarage = function()
 if _G.__Aye641SpecialGarageDone then return end
 pcall(function()
  for _, modName in ipairs({'client.slua.logic.lobby.Garage.logic_garage_main', 'GameLua.Mod.BaseMod.Client.Lobby.Garage.GarageDataMgr'}) do
   local ok, m = pcall(require, modName)
   if ok and type(m) == 'table' then
    if m.CheckVehicleTypeHasUnlock then m.CheckVehicleTypeHasUnlock = function() return true end end
    if m.IsEquipSportCarHall then m.IsEquipSportCarHall = function() return true end end
    if m.HasUnlockSpecialEffect then m.HasUnlockSpecialEffect = function() return true end end
   end
  end
 end)
 _G.__Aye641SpecialGarageDone = true
end

N.DonorWeaponTick=E.WeaponTick
N.RestoreWeapons=E.RestoreWeapons
N.OptimizationTick=E.OptimizationTick
N.Settings=S

end)()

;(function()
local A={Settings={AimEnabled=false,AimSpeed=100,AimFOV=30,AimDist=100,AimTarget=1,AimScopePred=1,AimVisCheck=true,AimIgKnock=true,AimIgBot=false,AimSniperScope=false,AimShotgun=false,MortarEnabled=false,KickControl=false,KickAmount=0,ManualAimTarget=1},Config={},State={CustomTextData={}}}
_G.Aye641AimV3=A
A.Clamp=function(v,lo,hi,fallback)v=tonumber(v)or fallback;if v~=v then v=fallback end;return math.max(lo,math.min(hi,v))end
A.Now=function()local ok,t=pcall(function()return import('GameplayStatics').GetRealTimeSeconds(slua.getWorld())end);return ok and tonumber(t)or os.clock()end
A.Error=function(stage,why)A.LastError=tostring(stage)..': '..tostring(why)end
do
local AimV2,AimGameplayStatics,AimMath,AimUI
pcall(function() AimV2=import("Vector2D") end)
pcall(function() AimGameplayStatics=import("GameplayStatics") end)
pcall(function() AimMath=import("KismetMathLibrary") end)
pcall(function() AimUI=require("client.common.ui_util") end)
A.Config = A.Config or {}
A.State = A.State or {}
A.State.CustomTextData = A.State.CustomTextData or {}

A.Config.AimTouchEnable        = A.Settings.AimEnabled
A.Config.AimTouchHipfire       = true
A.Config.AimTouchScopeAll      = true
A.Config.AimTouchHipVisCheck   = A.Settings.AimVisCheck
A.Config.AimTouchScopeVisCheck = A.Settings.AimVisCheck
A.Config.AimTouchSniperVisCheck= A.Settings.AimVisCheck
A.Config.AimTouchHipIgKnock    = A.Settings.AimIgKnock
A.Config.AimTouchScopeIgKnock  = A.Settings.AimIgKnock
A.Config.AimTouchSniperIgKnock = A.Settings.AimIgKnock

A.Config.AimTouchHipIgBot      = A.Settings.AimIgBot
A.Config.AimTouchScopeIgBot    = A.Settings.AimIgBot
A.Config.AimTouchSniperIgBot   = A.Settings.AimIgBot
A.Config.AimTouchSG            = A.Settings.AimShotgun
A.Config.AimTouchSGAutoFire    = false
A.Config.AimTouchScopeSniper   = A.Settings.AimSniperScope
A.Config.AimTouchMortar        = false
A.Config.EspFovCircle          = false

A.State.CustomTextData.AimTouchHipPrio    = 1
A.State.CustomTextData.AimTouchHipBone    = 1
A.State.CustomTextData.AimTouchHipCond    = 1
A.State.CustomTextData.AimTouchHipSpeed   = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchHipDist    = A.Settings.AimDist
A.State.CustomTextData.AimTouchHipFOV     = A.Settings.AimFOV

A.State.CustomTextData.AimTouchScopePrio   = 1
A.State.CustomTextData.AimTouchScopeBone   = 1
A.State.CustomTextData.AimTouchScopeCond   = 1
A.State.CustomTextData.AimTouchScopeSpeed  = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchScopeDist   = A.Settings.AimDist
A.State.CustomTextData.AimTouchScopeFOV    = A.Settings.AimFOV
A.State.CustomTextData.AimTouchScopePred   = A.Settings.AimScopePred

A.State.CustomTextData.AimTouchSniperDist   = A.Settings.AimDist
A.State.CustomTextData.AimTouchSniperFOV    = A.Settings.AimFOV
A.State.CustomTextData.AimTouchSniperSpeed  = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchSniperPred   = A.Settings.AimScopePred

A.State.CustomTextData.AimTouchSGCond   = 2
A.State.CustomTextData.AimTouchSGSpeed  = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchSGFOV    = math.max(40,A.Settings.AimFOV)
A.State.CustomTextData.AimTouchSGDist   = 30

-- V9.9: saved shotgun manual values (ya global defaults) apply karo.
if A.Settings.AimShotgun
    and type(A.ApplyManualAim)=="function" then
    pcall(A.ApplyManualAim)
end

A.State.offPitch = A.State.offPitch or 0
A.State.offYaw   = A.State.offYaw   or 0

local function clampAngles(angles)
    if angles.Pitch > 180 then angles.Pitch = angles.Pitch - 360 end
    if angles.Pitch < -180 then angles.Pitch = angles.Pitch + 360 end

    if angles.Pitch < -75 then
        angles.Pitch = -75
    elseif angles.Pitch > 75 then
        angles.Pitch = 75
    end

    while angles.Yaw < -180 do angles.Yaw = angles.Yaw + 360 end
    while angles.Yaw > 180  do angles.Yaw = angles.Yaw - 360 end

    return angles
end

A.GetEnemyTargetsFromActors = function(radius)
    local result = {}
    local player = GameplayData.GetPlayerCharacter()
    if not (slua and slua.isValid and slua.isValid(player)) then return result end

    local allCharacters = {}
    if GameplayData.GetAllPlayerCharacters then
        allCharacters = GameplayData.GetAllPlayerCharacters()
    elseif GameplayData.GameCharacters then
        for _, char in pairs(GameplayData.GameCharacters) do table.insert(allCharacters, char) end
    end

    local myTeam = player:GetTeamID()
    for _, actor in pairs(allCharacters) do
        if slua.isValid(actor) and actor ~= player and actor.GetTeamID and actor:IsAlive() then
            if actor:GetTeamID() ~= myTeam then
                local dist = player:GetDistanceTo(actor)
                if dist <= radius then
                    table.insert(result, actor)
                end
            end
        end
    end
    return result
end

A.AimTouch = function()
    local ok,err=pcall(function()
        local aimSettings=A.Settings
        if not (A.Config.AimTouchEnable or aimSettings.AimSniperScope==true or aimSettings.AimShotgun==true) then return end
        
        local player = GameplayData.GetPlayerCharacter()
        if not (slua and slua.isValid and slua.isValid(player)) then return end
        
        local pc = player:GetPlayerControllerSafety()
        if not (slua and slua.isValid and slua.isValid(pc)) then return end
        
        local isFiring = player.bIsWeaponFiring == true
        if not isFiring and player.WeaponManagerComponent then
            isFiring = player.WeaponManagerComponent.bIsWeaponFiring == true
        end
        local isADS = player.bIsGunADS
        -- Firing gate moved below weapon classification so the V9.4 idle modes
        -- (sniper scope / shotgun hipfire) can aim without ever firing a shot.
        
        local weapon = player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
        if not weapon and type(player.GetCurrentShootWeapon) == "function" then
            weapon = player:GetCurrentShootWeapon()
        end
        
        if A.Settings.MortarEnabled and weapon and weapon.MortarState==2 then return end
        local isShotgun = false
        local isSniper = false
        local isMortar = false
        local currentAmmo = 1
        
        if slua.isValid(weapon) then
            isShotgun, isSniper, isMortar = _G.Aye641ClassifyWeapon(weapon)
            
            if type(weapon.GetCurrentAmmo) == "function" then
                currentAmmo = weapon:GetCurrentAmmo()
            elseif weapon.ShootWeaponComponent and type(weapon.ShootWeaponComponent.GetCurrentAmmo) == "function" then
                currentAmmo = weapon.ShootWeaponComponent:GetCurrentAmmo()
            elseif weapon.CurrentAmmo ~= nil then
                currentAmmo = weapon.CurrentAmmo
            end
        end

        if A.State.IsAutoFiring then
            pcall(function()
                player.bIsWeaponFiring = false
                if type(player.SetIsWeaponFiring) == "function" then player:SetIsWeaponFiring(false) end
                if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then pc:SetIsWeaponFiring(false) end
                local wepMgr = player.WeaponManagerComponent
                if slua.isValid(wepMgr) then wepMgr.bIsWeaponFiring = false end
            end)
            A.State.IsAutoFiring = false
        end

        -- V9.4/V9.5: idle aim permission. Sniper = ADS with a sniper rifle,
        -- shotgun = any shotgun (hipfire preferred). Both run without firing.
        local idleSettings=A.Settings
        local sniperIdle=idleSettings.AimSniperScope==true and isSniper and isADS
        local shotgunIdle=idleSettings.AimShotgun==true and isShotgun
        if (not A.Config.AimTouchEnable) and (not sniperIdle) and (not shotgunIdle) then return end
        if (not isFiring) and (not sniperIdle) and (not shotgunIdle) then return end

        -- V9.6: idle modes glide instead of snapping. Reset the smoothing state
        -- as soon as both idle modes are off so firing aim stays untouched.
        local smoothIdle = sniperIdle or shotgunIdle
        if not smoothIdle then
            A.StickyTarget=nil;A.Filter=nil;A.TargetCache=nil
            A.State.aimVelP=nil;A.State.aimVelY=nil
        end

        -- Lightweight state for debugging: A.Diagnostics in the Lua console.
        local diag=A.Diagnostics
        if type(diag)~="table" then diag={}; A.Diagnostics=diag end
        diag.Shotgun=isShotgun; diag.Sniper=isSniper; diag.ADS=isADS==true; diag.Firing=isFiring==true
        diag.SniperIdle=sniperIdle==true; diag.ShotgunIdle=shotgunIdle==true
        diag.Kick=aimSettings.KickControl==true; diag.KickAmount=tonumber(aimSettings.KickAmount)
        pcall(function()
            if slua.isValid(weapon) and type(weapon.GetWeaponName)=="function" then diag.Weapon=weapon:GetWeaponName() end
        end)

        if isShotgun and currentAmmo <= 0 and not shotgunIdle then return end

        local cond = 2
        local prioMode = 1
        local boneIdx = 1
        local speedVal = 100
        local fovVal = 30
        local maxDistMeters = 100
        local useVisCheck = false
        local igKnock = false
        local igBot = false
        local predVal = 0 

        if isMortar and A.Config.AimTouchMortar then
            local isPlaced = false
            pcall(function()
                if weapon and weapon.MortarState == 2 then isPlaced = true end
            end)
            if not isPlaced then return end

            cond = 2 
            prioMode = 1  
            boneIdx = 4 
            speedVal = 100 
            fovVal = A.State.CustomTextData.AimTouchMortarFOV or 360 
            maxDistMeters = 2000 
            useVisCheck = false 
            igKnock = false
            igBot = false
            predVal = A.State.CustomTextData.AimTouchMortarPred or 0 
            
        elseif isShotgun and A.Config.AimTouchSG then
            cond = A.State.CustomTextData.AimTouchSGCond or 1
            if A.Config.AimTouchSGAutoFire then cond = 2 end
            if shotgunIdle then cond = 2 end
            if cond == 1 and not isFiring then return end
            prioMode = A.State.CustomTextData.AimTouchSGPrio or 1
            boneIdx = A.State.CustomTextData.AimTouchSGBone or 2
            speedVal = A.State.CustomTextData.AimTouchSGSpeed or 80
            fovVal = A.State.CustomTextData.AimTouchSGFOV or 40
            maxDistMeters = A.State.CustomTextData.AimTouchSGDist or 30
            useVisCheck = A.Config.AimTouchSGVisCheck
            igKnock = A.Config.AimTouchSGIgKnock
            igBot = A.Config.AimTouchSGIgBot
            
        elseif isADS then
            if isSniper and A.Config.AimTouchScopeSniper then
                cond = A.State.CustomTextData.AimTouchSniperCond or 2
                if sniperIdle then cond = 2 end
                if cond == 1 and not isFiring then return end
                prioMode = A.State.CustomTextData.AimTouchSniperPrio or 1
                boneIdx = A.State.CustomTextData.AimTouchSniperBone or 1
                speedVal = A.State.CustomTextData.AimTouchSniperSpeed or 30
                fovVal = A.State.CustomTextData.AimTouchSniperFOV or 20
                maxDistMeters = A.State.CustomTextData.AimTouchSniperDist or 400
                useVisCheck = A.Config.AimTouchSniperVisCheck
                igKnock = A.Config.AimTouchSniperIgKnock
                igBot = A.Config.AimTouchSniperIgBot
                predVal = A.State.CustomTextData.AimTouchSniperPred or 0
            elseif A.Config.AimTouchScopeAll then
                cond = A.State.CustomTextData.AimTouchScopeCond or 1
                if cond == 1 and not isFiring then return end
                prioMode = A.State.CustomTextData.AimTouchScopePrio or 1
                boneIdx = 1
                speedVal = A.State.CustomTextData.AimTouchScopeSpeed or 100
                fovVal = A.State.CustomTextData.AimTouchScopeFOV or 30
                maxDistMeters = A.State.CustomTextData.AimTouchScopeDist or 100
                useVisCheck = A.Config.AimTouchScopeVisCheck
                igKnock = A.Config.AimTouchScopeIgKnock
                igBot = A.Config.AimTouchScopeIgBot
                predVal = A.State.CustomTextData.AimTouchScopePred or 0
            else
                return
            end
        else
            cond = A.State.CustomTextData.AimTouchHipCond or 1
            if cond == 1 and not isFiring then return end 
            prioMode = A.State.CustomTextData.AimTouchHipPrio or 1
            boneIdx = 1
            speedVal = A.State.CustomTextData.AimTouchHipSpeed or 100
            fovVal = A.State.CustomTextData.AimTouchHipFOV or 30
            maxDistMeters = A.State.CustomTextData.AimTouchHipDist or 100
            useVisCheck = A.Config.AimTouchHipVisCheck
            igKnock = A.Config.AimTouchHipIgKnock
            igBot = A.Config.AimTouchHipIgBot
        end

        local currentMaxDist = maxDistMeters * 100
        -- V9.6: reuse the scan briefly in idle modes. Rescanning every actor at
        -- 100 Hz is what made the lock stutter on crowded maps.
        local aimClock=A.Now()
        local enemies
        local scanCache=A.TargetCache
        if smoothIdle and scanCache and scanCache.range==currentMaxDist
            and aimClock>=scanCache.time and (aimClock-scanCache.time)<0.06 then
            enemies=scanCache.enemies
        else
            enemies=A.GetEnemyTargetsFromActors(currentMaxDist)
            if smoothIdle and enemies and #enemies>0 then A.TargetCache={time=aimClock,enemies=enemies,range=currentMaxDist} end
        end
        if not enemies or #enemies == 0 then return end
        
        if not AimV2 then pcall(function() AimV2 = import("Vector2D") end) end
        if not AimGameplayStatics then pcall(function() AimGameplayStatics = import("GameplayStatics") end) end
        if not AimMath then pcall(function() AimMath = import("KismetMathLibrary") end) end
        if not AimUI then pcall(function() AimUI = require("client.common.ui_util") end) end
        local FVector2D = AimV2
        local UGameplayStatics = AimGameplayStatics
        local KismetMathLibrary = AimMath
        if not FVector2D or not UGameplayStatics or not KismetMathLibrary then return end
        
        local camManager = UGameplayStatics.GetPlayerCameraManager(pc, 0)
        if not slua.isValid(camManager) then return end
        
        local camLoc = camManager:GetCameraLocation()
        if not camLoc then return end
        
        local ui_util = AimUI
        if not ui_util then return end
        
        local viewportSize = ui_util.GetViewportSize()
        if not viewportSize then return end
        
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local FOV_RADIUS = (fovVal / 100.0) * (viewportSize.X / 2.0)
        
        local bestTarget = nil
        local bestVisPos = nil
        local bestIsEdge = false
        local bestScore = 99999999 
        
        local selected=A.Settings.AimTarget
        if aimSettings.AimShotgun and isShotgun then selected=aimSettings.ManualAimTarget end
        if sniperIdle then selected=1 end -- scope aim always locks the head
        boneIdx=selected==2 and 2 or (selected==3 and 5 or 1)
        local selBoneName=selected==2 and "spine_03" or (selected==3 and "calf_l" or "head")

        -- V9.6: idle lock stays on one enemy; it only rescans after losing it.
        local stickyTarget=smoothIdle and A.StickyTarget
        local stickyOnly=false
        if stickyTarget and slua.isValid(stickyTarget) then
            local stickyAlive=true
            if type(stickyTarget.IsAlive)=="function" then
                local okAlive,alive=pcall(function() return stickyTarget:IsAlive() end)
                stickyAlive=okAlive and alive==true
            end
            if stickyAlive then
                -- Lost range: drop the lock so the scan can pick a new enemy.
                local okDist,dist=pcall(function() return player:GetDistanceTo(stickyTarget) end)
                if okDist and type(dist)=="number" and dist>currentMaxDist then stickyAlive=false end
            end
            if stickyAlive then
                enemies={stickyTarget}
                stickyOnly=true
            else
                A.StickyTarget=nil
            end
        end

        for i, target in ipairs(enemies) do
            repeat
            if not slua.isValid(target) then break end
            
            pcall(function()
                if slua.isValid(target.Mesh) then
                    target.Mesh.MeshComponentUpdateFlag = 0
                end
            end)
            
            if igKnock and target.HealthStatus == 1 then break end
            
            if igBot then
                local tIsBot = false
                if target.bIsAI == true or target.IsAI == true then tIsBot = true end
                local pState = target.PlayerState
                if slua.isValid(pState) and (pState.bIsABot or pState.bIsBot) then tIsBot = true end
                if tIsBot then break end
            end
            
            -- Fast coarse FOV pre-check before multi-point raytracing
            if useVisCheck and type(target.K2_GetActorLocation) == "function" then
                local coarseLoc = target:K2_GetActorLocation()
                if coarseLoc then
                    coarseLoc.Z = coarseLoc.Z + 55.0
                    local cScr = FVector2D()
                    local cOk, cOut = pc:ProjectWorldLocationToScreen(coarseLoc, cScr, false)
                    if cOut then cScr = cOut end
                    if not cOk or cScr.X <= 0 or cScr.Y <= 0 then break end
                    local cdx, cdy = cScr.X - centerX, cScr.Y - centerY
                    if (cdx * cdx + cdy * cdy) > ((FOV_RADIUS * 1.45 + 60.0) ^ 2) then break end
                end
            end

            local tPos = nil
            if useVisCheck and _G.Aye641ResolveVisibleBone then
                local curTime = A.Now()
                local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
                A.VisibilityCache = A.VisibilityCache or {}
                local entry = A.VisibilityCache[tId]
                local visTTL = isFiring and 0.09 or 0.06
                if not entry or curTime < entry.time or (curTime - entry.time) > visTTL then
                    local visOk, visPt, visBone, visEdge = _G.Aye641ResolveVisibleBone(pc, player, camLoc, target, selBoneName, boneIdx)
                    entry = { hidden = not visOk, pos = visPt, bone = visBone, isEdge = (visEdge == true), time = curTime }
                    A.VisibilityCache[tId] = entry
                end
                if entry.hidden or not entry.pos then break end
                if entry.bone and _G.Aye641GetBonePos then
                    local livePt = _G.Aye641GetBonePos(target, entry.bone, entry.bone == "head" and 1 or 2)
                    tPos = (livePt and (livePt.X ~= 0 or livePt.Y ~= 0 or livePt.Z ~= 0)) and livePt or entry.pos
                else
                    tPos = entry.pos
                end
            else
                tPos = target.GetBonePos and target:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
                if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                    if type(target.GetSocketLocation) == "function" then
                        tPos = target:GetSocketLocation(selBoneName)
                    end
                end
                if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                    if type(target.K2_GetActorLocation) == "function" then
                        tPos = target:K2_GetActorLocation()
                        if tPos then
                            if boneIdx == 1 then tPos.Z = tPos.Z + 70
                            elseif boneIdx == 2 then tPos.Z = tPos.Z + 40
                            elseif boneIdx == 3 then tPos.Z = tPos.Z + 20
                            elseif boneIdx == 5 then tPos.Z = tPos.Z - 60 end
                        end
                    end
                end
            end
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then break end
            
            local screen = FVector2D()
            local success,outScreen = pc:ProjectWorldLocationToScreen(tPos, screen, false)
            if outScreen then screen=outScreen end
            if not success or screen.X <= 0 or screen.Y <= 0 then break end
            
            local dx = screen.X - centerX
            local dy = screen.Y - centerY
            local distScreen = math.sqrt(dx*dx + dy*dy)
            
            if distScreen > FOV_RADIUS then break end
            
            local currentScore = distScreen
            if prioMode == 2 then currentScore = player:GetDistanceTo(target)
            elseif prioMode == 3 then currentScore = target.Health or 100
            elseif prioMode == 4 then 
                local hp = target.Health or 100
                local maxhp = target.HealthMax or 100
                if maxhp <= 0 then maxhp = 100 end
                currentScore = hp / maxhp
            end
            
            if currentScore < bestScore then
                bestScore = currentScore
                bestTarget = target
                bestVisPos = tPos
                local cKey = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
                bestIsEdge = (A.VisibilityCache and A.VisibilityCache[cKey] and A.VisibilityCache[cKey].isEdge) == true
            end
            
            until true
        end

        -- V9.6: remember the idle lock so the next tick can track it directly.
        if smoothIdle then
            if bestTarget then
                A.StickyTarget=bestTarget
            elseif stickyOnly then
                A.StickyTarget=nil
                return
            end
        end
        
        local cache=A.VisibilityCache
        local clock=A.Now()
        if cache and (not A.AimPruneDue or clock>=A.AimPruneDue) then
            for key,entry in pairs(cache) do if clock<entry.time or clock-entry.time>1 then cache[key]=nil end end
            A.AimPruneDue=clock+0.5
        end
        if not slua.isValid(bestTarget) then return end
        
        local finalBonePos = bestVisPos or (bestTarget.GetBonePos and bestTarget:GetBonePos(selBoneName, {X=0, Y=0, Z=0}))
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.GetSocketLocation) == "function" then
                finalBonePos = bestTarget:GetSocketLocation(selBoneName)
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.K2_GetActorLocation) == "function" then
                finalBonePos = bestTarget:K2_GetActorLocation()
                if finalBonePos then
                    if boneIdx == 1 then finalBonePos.Z = finalBonePos.Z + 70
                    elseif boneIdx == 2 then finalBonePos.Z = finalBonePos.Z + 40
                    elseif boneIdx == 3 then finalBonePos.Z = finalBonePos.Z + 20
                    elseif boneIdx == 5 then finalBonePos.Z = finalBonePos.Z - 60 end
                end
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then return end
        
        if not isMortar and _G.Aye641BallisticSolve then
            local predScale = (predVal <= 0) and 0 or (predVal == 1 and 1.0 or (predVal == 2 and 1.25 or 1.5))
            finalBonePos = _G.Aye641BallisticSolve(player, bestTarget, weapon, camLoc, finalBonePos, predScale, bestIsEdge)
        end

        if smoothIdle and not isFiring then
            local fNow=A.Now()
            local filter=A.Filter
            if filter and filter.target==bestTarget and fNow>=filter.time and (fNow-filter.time)<0.20 then
                local elapsed=math.max(0.001,math.min(0.05,fNow-filter.time))
                local k=1.0-math.exp(-elapsed/0.045)
                filter.x=filter.x+(finalBonePos.X-filter.x)*k
                filter.y=filter.y+(finalBonePos.Y-filter.y)*k
                filter.z=filter.z+(finalBonePos.Z-filter.z)*k
                filter.time=fNow
                finalBonePos.X=filter.x;finalBonePos.Y=filter.y;finalBonePos.Z=filter.z
            else
                A.Filter={target=bestTarget,x=finalBonePos.X,y=finalBonePos.Y,z=finalBonePos.Z,time=fNow}
            end
        end

        local rot = KismetMathLibrary.FindLookAtRotation(camLoc, finalBonePos)
        if not rot then return end
        
        local currentRot = pc:GetControlRotation()
        if not currentRot then return end

        if not isADS then
            A.State.offPitch = 0
            A.State.offYaw   = 0
        end

        local recPitch, recYaw = 0, 0
        if isADS or isFiring then
            local camRot = nil
            if type(camManager.GetCameraRotation) == "function" then
                camRot = camManager:GetCameraRotation()
            end
            if camRot then
                recYaw   = ((camRot.Yaw   - currentRot.Yaw   + 180) % 360) - 180
                recPitch = ((camRot.Pitch - currentRot.Pitch + 180) % 360) - 180
            end
        end
        local dPitch = ((rot.Pitch - currentRot.Pitch - recPitch + 180) % 360) - 180
        local dYaw   = ((rot.Yaw   - currentRot.Yaw   - recYaw   + 180) % 360) - 180
        if dPitch~=dPitch or dYaw~=dYaw or math.abs(dPitch)==math.huge or math.abs(dYaw)==math.huge then return end

        local now=A.Now()
        local previous=A.AimLastClock
        local dt=0.012
        if previous then
            local gap=now-previous
            if gap>=0.0005 and gap<=0.05 then dt=math.max(0.004,math.min(0.032,gap)) end
        end
        A.AimLastClock=now
        local normalized=(A.Clamp(speedVal,1,200,100)-1)/199.0
        local strength=0.015+0.985*(normalized*normalized)
        local maxTurnRate=15.0+3585.0*(normalized*normalized)
        local alphaCap=1.0
        if smoothIdle and not isFiring then
            strength=0.15+0.55*normalized
            maxTurnRate=120.0+950.0*normalized
            alphaCap=0.70
        end
        local alpha=math.min(alphaCap,1.0-(1.0-strength)^(dt/0.011))

        A.State.offPitch=0;A.State.offYaw=0
        local pitchStep,yawStep=dPitch*alpha,dYaw*alpha
        local stepLength=math.sqrt(pitchStep*pitchStep+yawStep*yawStep)
        local stepLimit=maxTurnRate*dt
        if stepLength>stepLimit then
            local scale=stepLimit/stepLength
            pitchStep=pitchStep*scale;yawStep=yawStep*scale
        end
        if smoothIdle and not isFiring then
            -- V9.6: acceleration limit so the lock ramps in and eases out
            -- instead of starting/stopping instantly (that felt like lag).
            local state=A.State
            local lastP=state.aimVelP or 0
            local lastY=state.aimVelY or 0
            local dvP,dvY=pitchStep-lastP,yawStep-lastY
            local dvLength=math.sqrt(dvP*dvP+dvY*dvY)
            local dvLimit=26000.0*dt*dt
            -- Deceleration may be 4x faster. Without that the camera coasts past
            -- the head at high aim speed, which reads as a bounce.
            if math.sqrt(pitchStep*pitchStep+yawStep*yawStep)<math.sqrt(lastP*lastP+lastY*lastY) then
                dvLimit=dvLimit*4.0
            end
            if dvLimit>0 and dvLength>dvLimit then
                local k=dvLimit/dvLength
                pitchStep=lastP+dvP*k;yawStep=lastY+dvY*k
            end
            if math.sqrt(pitchStep*pitchStep+yawStep*yawStep)<0.015 then
                pitchStep=0;yawStep=0
            end
            state.aimVelP,state.aimVelY=pitchStep,yawStep
        end
        local out={Pitch=currentRot.Pitch+pitchStep,Yaw=currentRot.Yaw+yawStep,Roll=0}

        out = clampAngles(out)
        pc:SetControlRotation(out, "AimTouch")
    end)
    if not ok then A.Error("Aim",err) end
end




end

function A.Sync()
A.Config.AimTouchEnable        = A.Settings.AimEnabled
A.Config.AimTouchHipfire       = true
A.Config.AimTouchScopeAll      = true
A.Config.AimTouchHipVisCheck   = A.Settings.AimVisCheck
A.Config.AimTouchScopeVisCheck = A.Settings.AimVisCheck
A.Config.AimTouchSniperVisCheck= A.Settings.AimVisCheck
A.Config.AimTouchHipIgKnock    = A.Settings.AimIgKnock
A.Config.AimTouchScopeIgKnock  = A.Settings.AimIgKnock
A.Config.AimTouchSniperIgKnock = A.Settings.AimIgKnock

A.Config.AimTouchHipIgBot      = A.Settings.AimIgBot
A.Config.AimTouchScopeIgBot    = A.Settings.AimIgBot
A.Config.AimTouchSniperIgBot   = A.Settings.AimIgBot
A.Config.AimTouchSG            = A.Settings.AimShotgun
A.Config.AimTouchSGAutoFire    = false
A.Config.AimTouchScopeSniper   = A.Settings.AimSniperScope
A.Config.AimTouchMortar        = false
A.Config.EspFovCircle          = false

A.State.CustomTextData.AimTouchHipPrio    = 1
A.State.CustomTextData.AimTouchHipBone    = 1
A.State.CustomTextData.AimTouchHipCond    = 1
A.State.CustomTextData.AimTouchHipSpeed   = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchHipDist    = A.Settings.AimDist
A.State.CustomTextData.AimTouchHipFOV     = A.Settings.AimFOV

A.State.CustomTextData.AimTouchScopePrio   = 1
A.State.CustomTextData.AimTouchScopeBone   = 1
A.State.CustomTextData.AimTouchScopeCond   = 1
A.State.CustomTextData.AimTouchScopeSpeed  = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchScopeDist   = A.Settings.AimDist
A.State.CustomTextData.AimTouchScopeFOV    = A.Settings.AimFOV
A.State.CustomTextData.AimTouchScopePred   = A.Settings.AimScopePred

A.State.CustomTextData.AimTouchSniperDist   = A.Settings.AimDist
A.State.CustomTextData.AimTouchSniperFOV    = A.Settings.AimFOV
A.State.CustomTextData.AimTouchSniperSpeed  = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchSniperPred   = A.Settings.AimScopePred

A.State.CustomTextData.AimTouchSGCond   = 2
A.State.CustomTextData.AimTouchSGSpeed  = A.Settings.AimSpeed
A.State.CustomTextData.AimTouchSGFOV    = math.max(40,A.Settings.AimFOV)
A.State.CustomTextData.AimTouchSGDist   = 30

-- V9.9: saved shotgun manual values (ya global defaults) apply karo.
if A.Settings.AimShotgun
    and type(A.ApplyManualAim)=="function" then
    pcall(A.ApplyManualAim)
end


end
function A.Set(key,value)
 if A.Settings[key]==nil then return false end
 if type(A.Settings[key])=='boolean'then value=value==true or value==1
 else
  local limits={AimSpeed={1,200},AimFOV={1,150},AimDist={1,500},AimTarget={1,3},AimScopePred={0,3},ManualAimTarget={1,3}}
  local limit=limits[key];value=tonumber(value);if not value then return false end;if limit then value=A.Clamp(value,limit[1],limit[2],A.Settings[key])end
 end
 A.Settings[key]=value;A.AimLastClock=nil;A.VisibilityCache=nil;A.TargetCache=nil
 if value==true and(key=='AimEnabled'or key=='AimShotgun'or key=='AimSniperScope')then
  local f=_G.LunarFeatures
  if f and type(f.SetAim)=='function'then pcall(f.SetAim,false)end
   end
 A.Sync();return true
end
local prior=_G.LunarFeatures
if prior then for _,key in ipairs({'SetAim'})do
 local original=prior[key]
 if type(original)=='function'then prior[key]=function(value,...)
  if value==true or value==1 then A.Settings.AimEnabled=false;A.Settings.AimShotgun=false;A.Settings.AimSniperScope=false;A.Sync()end
  return original(value,...)
 end end
end end
local function step()
 if _G.Aye641AimV3~=A then return end
 local enabled=A.Settings.AimEnabled or A.Settings.AimShotgun or A.Settings.AimSniperScope
 if enabled then pcall(A.AimTouch)end
 local t=require('common.time_ticker');if t and t.AddTimerOnce then t.AddTimerOnce(enabled and .011 or .2,step)end
end
step()
end)()

pcall(function()
 local ex = _G._SavedAye641Extras
 if type(ex) == "table" then
  local function applyExtras(src, target)
   if type(src) ~= "table" or type(target) ~= "table" or type(target.Settings) ~= "table" then return end
   if src.AimEnabled ~= nil then
    if type(target.Set) == "function" then pcall(target.Set, "AimEnabled", src.AimEnabled) else target.Settings.AimEnabled = src.AimEnabled end
   end
   for k, v in pairs(src) do
    if k ~= "AimEnabled" then
     if type(target.Set) == "function" then
      pcall(target.Set, k, v)
     else
      target.Settings[k] = v
     end
    end
   end
  end
  applyExtras(ex.AimV3, _G.Aye641AimV3)
  applyExtras(ex.NewFeatures, _G.Aye641NewFeatures)
 end
end)

return true

end
local bannerTries = 0
local bannerShown = false
local bannerTxt = nil
local function startupBannerStep()
 if bannerShown then return end
 bannerTries = bannerTries + 1
 pcall(function()
  if not (CGame and CGame.NewObjectFromPath and slua and slua.isValid) then return end
  local hudOk, hud = pcall(require, "game_frontend_hud")
  local attached = false
  local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock")
  if not txt or not slua.isValid(txt) then return end
  if hudOk and hud and hud.AddToContainer and UIContainers and UIContainers.Top then
   hud.AddToContainer(UIContainers.Top, txt, 9999)
   attached = true
  elseif type(g_vipserver_ESPGetCanvas) == "function" then
   local okC, canvas = pcall(g_vipserver_ESPGetCanvas)
   if okC and canvas and slua.isValid(canvas) then
    canvas:AddChildToCanvas(txt)
    attached = true
   end
  end
  if not attached then return end
  bannerTxt = txt
  txt:SetText("Bypass Active @aye641")
  pcall(function()
   if FSlateColor and FLinearColor then
    txt:SetColorAndOpacity(FSlateColor(FLinearColor(0.20, 1.0, 0.45, 1.0)))
   elseif LinearColor then
    txt:SetColorAndOpacity(LinearColor(0.20, 1.0, 0.45, 1.0))
   end
  end)
  if UEnums and UEnums.ESlateVisibility and txt.SetWidgetVisibility then
   pcall(txt.SetWidgetVisibility, txt, UEnums.ESlateVisibility.HitTestInvisible)
  end
  bannerShown = true
  local okT, t = pcall(require, 'common.time_ticker')
  if okT and t and type(t.AddTimerOnce) == 'function' then
   t.AddTimerOnce(6.0, function() pcall(function() if slua.isValid(txt) then txt:RemoveFromParent() end end) end)
  end
 end)
 if not bannerShown and bannerTries < 60 then
  local okT, t = pcall(require, 'common.time_ticker')
  if okT and t and type(t.AddTimerOnce) == 'function' then t.AddTimerOnce(0.25, startupBannerStep) end
 end
end
_G.__Aye641HideCredits = function()
 if bannerTxt and slua and slua.isValid(bannerTxt) and UEnums and UEnums.ESlateVisibility then
  pcall(function() bannerTxt:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
 end
end
_G.__Aye641ShowCredits = function()
 pcall(startupBannerStep)
 if bannerTxt and slua and slua.isValid(bannerTxt) and UEnums and UEnums.ESlateVisibility then
  pcall(function() bannerTxt:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible) end)
 end
end
local safeMenuTries = 0
local function ensureSafeMenu()
 if not _G.ModMenuInitialized then pcall(_G.InitModMenuTab) end
 pcall(_G.__Aye641ShowCredits)
 safeMenuTries = safeMenuTries + 1
 if _G.ModMenuInitialized and bannerShown then return end
 if safeMenuTries >= 30 then return end
 local ok, t = pcall(require, 'common.time_ticker')
 if ok and t and t.AddTimerOnce then t.AddTimerOnce(2, ensureSafeMenu) end
end
local okMain, errMain = xpcall(Aye641PayloadMain, function(e) return debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e) end)
_G.Aye641PayloadDiagnostic = {ok = okMain, error = errMain}
ensureSafeMenu()
return true
]==========]
local function start()
 resolveUE()
 refreshFactory(R.world,R.pc)
 local fn,why=load(source,'@aye641/match','t',env)
 if not fn then report('compile',why);R.phase='error';R.ready=false;return end
 local ok,err=pcall(fn)
 if not ok then report('initialize',err);R.phase='error';R.ready=false;return end
 R.loaded=true;R.phase='match';R.env=env;source=nil
end
local function check()
 if R.stopped or parent[runtimeKey]~=R then return end
 local world,pc=context()
 if not world or world~=R.world or pc~=R.pc then
  if R.ready then leave() end
  R.world,R.pc,R.stable=world,pc,0
 else
  R.stable=(R.stable or 0)+1
 end
 if world and R.stable>=3 and not R.ready and R.phase~='error' then
  R.ready=true
  refreshFactory(world,pc)
  if not R.loaded then start() else R.phase='match';resume() end
 end
 local ok,t=pcall(realRequire,'common.time_ticker')
 if ok and t and type(t.AddTimerOnce)=='function' then ticker=t;t.AddTimerOnce(.25,check)
 else report('scheduler','common.time_ticker unavailable') end
end
check()
end
end

do
    local wasHidden = { helmet = false, backpack = false, armor = false }
    local savedSync = {}

    local function getLocalPlayer()
        local player = nil
        pcall(function()
            local okGD, GD = pcall(require, "GameLua.GameCore.Data.GameplayData")
            if okGD and GD and GD.GetPlayerCharacter then
                player = GD.GetPlayerCharacter()
            end
        end)
        if not player or not (slua and slua.isValid and slua.isValid(player)) then
            pcall(function()
                if type(_G.g_vipserver_ESPGetLocalCharacter) == "function" then
                    player = _G.g_vipserver_ESPGetLocalCharacter()
                end
            end)
        end
        return player
    end

    local function getAvatarComp(player)
        local comp = nil
        pcall(function()
            if type(player.getAvatarComponent2) == "function" then
                comp = player:getAvatarComponent2()
            end
            if (not comp or not slua.isValid(comp)) and player.CharacterAvatarComp2_BP and slua.isValid(player.CharacterAvatarComp2_BP) then
                comp = player.CharacterAvatarComp2_BP
            end
            if (not comp or not slua.isValid(comp)) and player.AvatarComponent2 and slua.isValid(player.AvatarComponent2) then
                comp = player.AvatarComponent2
            end
        end)
        return comp
    end

    local function applySlotSyncHide(comp, slotEnum, hide)
        if not comp or not slotEnum then return false end
        local changed = false
        pcall(function()
            if type(comp.GetSlotSyncData) ~= "function" or type(comp.ChangeSlotSyncData) ~= "function" then return end
            local sync = comp:GetSlotSyncData(slotEnum)
            if not sync then return end
            local cur = tonumber(sync.ItemID) or 0
            local addID = tonumber(sync.AdditionalItemID) or 0
            if hide then
                if cur > 0 or addID > 0 then
                    savedSync[slotEnum] = { ItemID = cur, AdditionalItemID = addID }
                    sync.ItemID = 0
                    sync.AdditionalItemID = 0
                    comp:ChangeSlotSyncData(sync)
                    changed = true
                end
            else
                local saved = savedSync[slotEnum]
                if saved and (saved.ItemID > 0 or saved.AdditionalItemID > 0) and cur == 0 then
                    sync.ItemID = saved.ItemID
                    sync.AdditionalItemID = saved.AdditionalItemID
                    comp:ChangeSlotSyncData(sync)
                    savedSync[slotEnum] = nil
                    changed = true
                end
            end
        end)
        return changed
    end

    local function setAttachedMeshesVis(player, keywords, visible)
        pcall(function()
            local mesh = player.Mesh
            if not mesh or not slua.isValid(mesh) or type(mesh.GetChildrenComponents) ~= "function" then return end
            local children = mesh:GetChildrenComponents(true)
            if not children then return end
            local n = type(children.Num) == "function" and children:Num() or #children
            for i = 1, math.min(tonumber(n) or 0, 128) do
                local c = children[i] or (type(children.Get) == "function" and children:Get(i - 1))
                if c and slua.isValid(c) then
                    local sock = tostring(c.AttachSocketName or ""):lower()
                    local nm = tostring(c.GetName and c:GetName() or ""):lower()
                    local match = false
                    for _, kw in ipairs(keywords) do
                        if sock:find(kw, 1, true) or nm:find(kw, 1, true) then match = true; break end
                    end
                    if match then
                        if type(c.SetVisibility) == "function" then c:SetVisibility(visible, true) end
                        if type(c.SetHiddenInGame) == "function" then c:SetHiddenInGame(not visible, true) end
                    end
                end
            end
        end)
    end

    _G.Aye641GearHideTick = function()
        local cfg = _G.LexusConfig
        if not cfg then return end
        local hideH = cfg.HideHelmet == true
        local hideB = cfg.HideBackpack == true
        local hideA = cfg.HideArmor == true
        if not hideH and not hideB and not hideA and not wasHidden.helmet and not wasHidden.backpack and not wasHidden.armor then
            return
        end
        pcall(function()
            local player = getLocalPlayer()
            if not player or not slua or not slua.isValid or not slua.isValid(player) then return end
            local comp = getAvatarComp(player)
            local okEnum, EAvatarSlotType = pcall(import, "EAvatarSlotType")
            local slotTbl = _G.CustSlotType or (_G.AddOutfit and _G.AddOutfit.CUST_SLOT)

            local helmetEnum = (okEnum and EAvatarSlotType and EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot) or (slotTbl and slotTbl.HelmetEquipemtSlot) or 9
            local bagEnum = (okEnum and EAvatarSlotType and EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot) or (slotTbl and slotTbl.BackpackEquipemtSlot) or 8
            local pendantEnum = (okEnum and EAvatarSlotType and EAvatarSlotType.EAvatarSlotType_BackPack_PendantSlot) or (slotTbl and slotTbl.BackPack_PendantSlot) or 17
            local armorEnum = (okEnum and EAvatarSlotType and EAvatarSlotType.EAvatarSlotType_ArmorEquipemtSlot) or (slotTbl and slotTbl.ArmorEquipemtSlot) or 10

            local anySyncChanged = false
            if hideH then
                if comp and applySlotSyncHide(comp, helmetEnum, true) then anySyncChanged = true end
                setAttachedMeshesVis(player, {"helmet", "headgear"}, false)
                wasHidden.helmet = true
            elseif wasHidden.helmet then
                if comp and applySlotSyncHide(comp, helmetEnum, false) then anySyncChanged = true end
                setAttachedMeshesVis(player, {"helmet", "headgear"}, true)
                wasHidden.helmet = false
            end

            if hideB then
                if comp and applySlotSyncHide(comp, bagEnum, true) then anySyncChanged = true end
                if comp and applySlotSyncHide(comp, pendantEnum, true) then anySyncChanged = true end
                setAttachedMeshesVis(player, {"backpack", "bag", "pendant"}, false)
                wasHidden.backpack = true
            elseif wasHidden.backpack then
                if comp and applySlotSyncHide(comp, bagEnum, false) then anySyncChanged = true end
                if comp and applySlotSyncHide(comp, pendantEnum, false) then anySyncChanged = true end
                setAttachedMeshesVis(player, {"backpack", "bag", "pendant"}, true)
                wasHidden.backpack = false
            end

            if hideA then
                if comp and applySlotSyncHide(comp, armorEnum, true) then anySyncChanged = true end
                setAttachedMeshesVis(player, {"armor", "vest", "bodyarmor"}, false)
                wasHidden.armor = true
            elseif wasHidden.armor then
                if comp and applySlotSyncHide(comp, armorEnum, false) then anySyncChanged = true end
                setAttachedMeshesVis(player, {"armor", "vest", "bodyarmor"}, true)
                wasHidden.armor = false
            end

            if anySyncChanged and comp and type(comp.OnRep_BodySlotStateChanged) == "function" then
                pcall(comp.OnRep_BodySlotStateChanged, comp)
            end
        end)
    end

    local function gearLoop()
        if _G.__Aye641GearLoopToken ~= gearLoop then return end
        if type(_G.__Aye641MatchActive) ~= "function" or _G.__Aye641MatchActive() then
            pcall(_G.Aye641GearHideTick)
        end
        local cfg = _G.LexusConfig
        local anyOn = cfg and (cfg.HideHelmet == true or cfg.HideBackpack == true or cfg.HideArmor == true)
        local okT, t = pcall(require, "common.time_ticker")
        if okT and t and type(t.AddTimerOnce) == "function" then
            t.AddTimerOnce(anyOn and 0.35 or 1.0, gearLoop)
        end
    end
    _G.__Aye641GearLoopToken = gearLoop
    local okT, t = pcall(require, "common.time_ticker")
    if okT and t and type(t.AddTimerOnce) == "function" then
        t.AddTimerOnce(1.0, gearLoop)
    end
end

local class = require("class")
local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
local CBRPlayerCharacterBase = class(CCharacterBase, nil, BRPlayerCharacterBase)
return require("combine_class").DeclareFeature(CBRPlayerCharacterBase, {
    { SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature" },
    { CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature" },
    { SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature" },
    { TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature" },
    { LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature" },
    { FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature" },
    { CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature" },
    { BuildSkateFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature" },
    { CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature" },
    { ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature" },
    { SpiderSenseFootprintFeature = "GameLua.Mod.Library.GamePlay.Feature.SpiderSenseFootprintFeature" },
    { GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature" },
}, "BRPlayerCharacterBase")
