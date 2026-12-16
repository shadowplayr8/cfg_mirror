_G.__AYE641_HOOKED_FNS = _G.__AYE641_HOOKED_FNS or setmetatable({}, { __mode = "k" })
_G.__AYE641_ORIG_STR = _G.__AYE641_ORIG_STR or setmetatable({}, { __mode = "k" })
_G.__AYE641_HOOK_ORIG = _G.__AYE641_HOOK_ORIG or setmetatable({}, { __mode = "k" })
_G.__AYE641_REQUIRE_HOOKS = _G.__AYE641_REQUIRE_HOOKS or {}

local function __aye641_register_hook(wrapper, orig, tag)
    if type(wrapper) ~= "function" then return wrapper end
    _G.__AYE641_HOOKED_FNS[wrapper] = true
    if type(orig) == "function" then
        _G.__AYE641_HOOK_ORIG[wrapper] = orig
        if not _G.__AYE641_ORIG_STR[wrapper] then
            local rawTs = _G.__AYE641_RAW_TOSTRING or tostring
            local ok, s = pcall(rawTs, orig)
            if ok and type(s) == "string" then
                _G.__AYE641_ORIG_STR[wrapper] = s
            end
        end
    end
    return wrapper
end
_G.__AYE641_REGISTER_HOOK = __aye641_register_hook

local function __aye641_register_require_hook(modName, cb)
    if type(modName) ~= "string" or type(cb) ~= "function" then return end
    local list = _G.__AYE641_REQUIRE_HOOKS[modName]
    if not list then
        list = {}
        _G.__AYE641_REQUIRE_HOOKS[modName] = list
    end
    list[#list + 1] = cb
end
_G.__AYE641_REGISTER_REQUIRE_HOOK = __aye641_register_require_hook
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
    if _G.__AYE641_KICK_MATCH_CHECK then pcall(_G.__AYE641_KICK_MATCH_CHECK) end
    if _G.__AYE641_ENSURE_ALL_HOOKS then pcall(_G.__AYE641_ENSURE_ALL_HOOKS, true) end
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
    if _G.__AYE641_KICK_MATCH_CHECK then pcall(_G.__AYE641_KICK_MATCH_CHECK) end
    if _G.__AYE641_ENSURE_ALL_HOOKS then pcall(_G.__AYE641_ENSURE_ALL_HOOKS, true) end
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
    if _G.__AYE641_ENSURE_ALL_HOOKS then pcall(_G.__AYE641_ENSURE_ALL_HOOKS, true) end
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
    if slua.isValid(self.ParachuteComponent) then
        self.ParachuteComponent.bServerSyncShouldCheckPassWall = false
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
local R={version=20,phase='waiting_match',ready=false,loaded=false,errors=0,hooks={},showUIObservers={},diagLog={},stable=0,gen=1,stopGen=1};parent[runtimeKey]=R
local function diag(tag,msg)
 local t=(parent.os and parent.os.clock and parent.os.clock()) or 0
 local log=R.diagLog
 log[#log+1]={t=t,phase=R.phase,tag=tostring(tag),msg=tostring(msg or '')}
 if #log>30 then table.remove(log,1) end
end
parent.__AYE641_GET_DIAG=function() return R.diagLog end
local realRequire=require
local pack=table.pack or function(...)return{n=select('#',...),...}end
local unpack=table.unpack or unpack
local env=setmetatable({},{__index=parent});env._G=env;env.__AYE641_PARENT_G=parent
local ticker=nil
local widgets=setmetatable({},{__mode='k'})
local function field(obj,key)
 if obj==nil then return nil end
 local ok,v=pcall(function()return obj[key]end);if ok then return v end
end
local shownErrs={}
local function report(stage,err)
 R.errors=R.errors+1;R.lastError=stage..': '..tostring(err)
 diag('err:'..tostring(stage), R.lastError)
 pcall(print,'[@aye641] '..runtimeKey..' '..R.lastError)
 local key=tostring(stage)..':'..tostring(err)
 if not shownErrs[key] then
  shownErrs[key]=true
  pcall(function()
   local Msg=realRequire('client.slua.logic.common.logic_common_msg_box')
   if Msg and Msg.Show then Msg.Show(1,'@aye641 '..tostring(stage),tostring(err),function()end,function()end,'OK','OK') end
  end)
 end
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
env.__Aye641Diag=diag
env.__Aye641TrackRuntimeHook=function(target,key,original,wrapper,flag,flag2)
 if type(target)~='table' or key==nil then return end
 for i=1,#R.hooks do
  local h=R.hooks[i]
  if h.target==target and h.key==key and h.wrapper==wrapper then return end
 end
 R.hooks[#R.hooks+1]={target=target,key=key,original=original,wrapper=wrapper,flag=flag,flag2=flag2}
end

local tickerProxy=nil
local function guarded(callback,once)
 local myStopGen=R.stopGen
 local function wrapped(...)
  if R.stopped or myStopGen~=R.stopGen then return end
  if active()then return callback(...)end
  if once and ticker and ticker.AddTimerOnce and myStopGen==R.stopGen and not R.stopped then
   local args=pack(...)
   ticker.AddTimerOnce(1.5,function()
    if R.stopped or myStopGen~=R.stopGen then return end
    return wrapped(unpack(args,1,args.n))
   end)
  end
 end
 return wrapped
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
 if ok and defs then if defs.ModMenu~=nil then R.menuPage=defs.ModMenu end; defs.ModMenu=nil end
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
 if env.SpeedHackState then env.SpeedHackState.timer=nil;env.SpeedHackState.currentChar=nil;env.SpeedHackState.active=false end
 env.LUCKY_EGG_TIMER=nil;parent.LUCKY_EGG_TIMER=nil
 env.__Aye641FPSWidget=nil;parent.__Aye641FPSWidget=nil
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
 else
  local uiMgr = parent.UIManager or (package and package.loaded and package.loaded["GameLua.Mod.BaseMod.Common.UI.UIManager"])
  if not R.menuPage or (type(uiMgr) == "table" and uiMgr._IsModMenuHooked ~= true) then
   if type(env.InitModMenuTab) == 'function' then
    env.ModMenuInitialized = false
    pcall(env.InitModMenuTab)
   end
  end
 end
 for _,key in ipairs({'Aye641AimV3'})do local a=env[key];if a then call(a.Sync)end end
 if env.MemoryConfig and env.MemoryConfig.SpeedHack==true then call(env.SetMemorySpeedHack,true) end
 call(env.ApplyProIpadView)
 call(env.__Aye641ResumeNewFeatures)
 call(env.g_vipserver_VIPShotESPForceRefresh)
 call(env.Aye641GearHideTick)
 call(env.__Aye641ShowCredits)
 if env.__AYE641_ENSURE_ALL_HOOKS then pcall(env.__AYE641_ENSURE_ALL_HOOKS, true) end
end
function R.Stop()
 if R.stopped then return end
 diag('stop','R.Stop invoked')
 if R.ready then pcall(leave) else cleanupWidgets() end
 R.stopped=true;R.ready=false;R.gen=R.gen+1;R.stopGen=(R.stopGen or 1)+1
 for i=#R.hooks,1,-1 do
  local h=R.hooks[i]
  if h.target and h.target[h.key]==h.wrapper then h.target[h.key]=h.original end
  if h.target and h.flag then h.target[h.flag]=nil end
  if h.target and h.flag2 then h.target[h.flag2]=nil end
 end
 R.hooks={};R.showUIObservers={}
 parent.__AYE641_IO_LOGBLOCK_HOOKED=nil
 parent.__AYE641_PROC_MAPS_OPEN_HOOKED=nil
 parent.__AYE641_KICK_MATCH_CHECK=nil
 parent.__AYE641_ENSURE_ALL_HOOKS=nil
 parent.ProcessEventHooked=nil
 parent.__AYE641_STEALTH_ACTIVE=nil
 env.__AYE641_STEALTH_ACTIVE=nil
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
_G.__AYE641_HOOKED_FNS = _G.__AYE641_HOOKED_FNS or setmetatable({}, { __mode = "k" })
_G.__AYE641_ORIG_STR = _G.__AYE641_ORIG_STR or setmetatable({}, { __mode = "k" })
_G.__AYE641_HOOK_ORIG = _G.__AYE641_HOOK_ORIG or setmetatable({}, { __mode = "k" })
_G.__AYE641_REQUIRE_HOOKS = _G.__AYE641_REQUIRE_HOOKS or {}
local __aye641_register_hook = _G.__AYE641_REGISTER_HOOK or function(wrapper, orig, tag)
    if type(wrapper) ~= "function" then return wrapper end
    _G.__AYE641_HOOKED_FNS[wrapper] = true
    if type(orig) == "function" then
        _G.__AYE641_HOOK_ORIG[wrapper] = orig
        if not _G.__AYE641_ORIG_STR[wrapper] then
            local rawTs = _G.__AYE641_RAW_TOSTRING or tostring
            local ok, s = pcall(rawTs, orig)
            if ok and type(s) == "string" then
                _G.__AYE641_ORIG_STR[wrapper] = s
            end
        end
    end
    return wrapper
end
_G.__AYE641_REGISTER_HOOK = __aye641_register_hook
local __aye641_register_require_hook = _G.__AYE641_REGISTER_REQUIRE_HOOK or function(modName, cb)
    if type(modName) ~= "string" or type(cb) ~= "function" then return end
    local list = _G.__AYE641_REQUIRE_HOOKS[modName]
    if not list then
        list = {}
        _G.__AYE641_REQUIRE_HOOKS[modName] = list
    end
    list[#list + 1] = cb
end
_G.__AYE641_REGISTER_REQUIRE_HOOK = __aye641_register_require_hook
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

_G.__AYE641_HOOKED_FNS = _G.__AYE641_HOOKED_FNS or setmetatable({}, { __mode = "k" })
local function hookMethod(tbl, key, wrapperFactory)
    if tbl == nil then return end
    local t = type(tbl)
    if t ~= "table" and t ~= "userdata" then return end
    local reg = _hookedMethods[tbl]
    if reg and reg[key] then return end
    local okGet, orig = pcall(function() return tbl[key] end)
    if not okGet or type(orig) ~= "function" then return end
    local wrapped = wrapperFactory(orig)
    __aye641_register_hook(wrapped, orig, tostring(key))
    local okSet = pcall(function() tbl[key] = wrapped end)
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

        local function patchGameReportConfig(cfg)
            if type(cfg) ~= "table" or _patchedTables[cfg] then return end
            _patchedTables[cfg] = true
            if type(cfg.BugglyConfigs) == "table" then
                for _, entry in pairs(cfg.BugglyConfigs) do
                    if type(entry) == "table" and type(entry.Conditions) == "table" then
                        entry.Conditions.Probability = 0
                        entry.Conditions.HitCount = 999999
                    end
                end
            end
            if type(cfg.ReplayConfigs) == "table" then
                for _, entry in pairs(cfg.ReplayConfigs) do
                    if type(entry) == "table" then
                        entry.ReportInterval = 999999
                        entry.MaxCountPerGame = 0
                    end
                end
            end
            if type(cfg.GetBugglyConfig) == "function" then
                hookMethod(cfg, "GetBugglyConfig", function(orig)
                    return function(...)
                        if isBypassActive() then return nil end
                        return orig(...)
                    end
                end)
            end
            if type(cfg.GetReplayConfig) == "function" then
                hookMethod(cfg, "GetReplayConfig", function(orig)
                    return function(...)
                        if isBypassActive() then return nil end
                        return orig(...)
                    end
                end)
            end
        end
        _G.__Aye641PatchGameReportConfig = patchGameReportConfig
        patchGameReportConfig(package.loaded["GameLua.Mod.BaseMod.GamePlay.GameReport.Config.GameReportConfig"])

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
-- ========================================================================
-- ⚡ 4B. EXTENDED MD5 / HIGGS / SUBSYSTEM BYPASS (@aye641 v20)
-- ========================================================================
local function InstallMD5Bypass()
    if _G.__MD5_BYPASS_LOADED then return end
    local FAKE_MD5 = "7b1c7b5608da3083097816106fc331f9"
    local function returnFakeMD5() return FAKE_MD5 end
    local function returnTrue() return true end
    local function nop() end

    local function patchFunctionsInTable(tbl)
        if type(tbl) ~= "table" then return end
        pcall(function()
            for k, v in pairs(tbl) do
                if type(v) == "function" then
                    local lk = tostring(k):lower()
                    if lk:match("md5") or lk:match("hash") or lk:match("crc") or
                       lk:match("sha1") or lk:match("sha256") or lk:match("sha512") or
                       lk:match("integrity") or lk:match("signature") or
                       lk:match("verifyfile") or lk:match("checkfile") then
                        tbl[k] = lk:match("md5") and returnFakeMD5 or returnTrue
                    end
                end
            end
        end)
    end

    local criticalModules = {
        "AvatarUtils", "TssSdk", "slua.loader", "slua.serialize"
    }
    for _, name in ipairs(criticalModules) do
        pcall(function()
            local mod = package.loaded[name] or _G[name]
            if mod then patchFunctionsInTable(mod) end
        end)
    end

    local globalHooks = {
        "MD5Hash", "CRC32", "SHA1", "SHA256", "HMAC",
        "CheckFileIntegrity", "VerifySignature", "FileMismatchReport",
        "OnFileCorrupted", "slua_verify", "check_slua_integrity",
        "GetMD5", "ComputeMD5", "VerifyFileIntegrity",
        "CheckMD5", "CheckFileMD5", "GetFileMD5"
    }
    for _, fn in ipairs(globalHooks) do
        if _G[fn] and type(_G[fn]) == "function" then
            _G[fn] = (fn:lower():match("md5") or fn:lower():match("hash")) and returnFakeMD5 or returnTrue
        end
    end

    -- io.open delegated to unified Gokuba/Security shield

    if _G.TssSdk then
        _G.TssSdk.GetFileMD5 = returnFakeMD5
        _G.TssSdk.VerifyFileSignature = returnTrue
        local oldRecv = _G.TssSdk.OnRecvData
        _G.TssSdk.OnRecvData = function(data)
            if type(data) == "string" and data:lower():match("md5") then return end
            if oldRecv then return oldRecv(data) end
        end
    end

    pcall(function()
        local okSM, SubsystemMgr = pcall(require, "GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if okSM and SubsystemMgr and type(SubsystemMgr.Get) == "function" then
            local checkers = {"FileCheckSubsystem", "AssetCheckSubsystem", "IntegrityCheckSubsystem", "PakCheckSubsystem"}
            for _, sn in ipairs(checkers) do
                local okSub, sub = pcall(SubsystemMgr.Get, SubsystemMgr, sn)
                if okSub and type(sub) == "table" then
                    sub.StartCheck = nop
                    sub.ReportAbnormalFile = nop
                end
            end
        end
    end)

    _G.__MD5_BYPASS_LOADED = true
end

local function InstallHiggsBypass()
    if _G.__HIGGS_BYPASS_LOADED then return end
    local function nop() end

    pcall(function()
        local okH, Higgs = pcall(require, "GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
        if okH and Higgs then
            local origInit = Higgs.Initialize or Higgs.ctor
            if origInit then
                Higgs.Initialize = function(self, ...)
                    self.bMHActive = false
                    self.bCallPreReplication = false
                    return origInit(self, ...)
                end
            else
                rawset(Higgs, "bMHActive", false)
                rawset(Higgs, "bCallPreReplication", false)
            end
        end
    end)

    local function poison_class(cls)
        if type(cls) ~= "table" then return end
        local mt = {
            __index = function() return nop end,
            __newindex = function() end,
            __call = nop,
        }
        pcall(setmetatable, cls, mt)
        rawset(cls, "bMHActive", false)
        rawset(cls, "bCallPreReplication", false)
        rawset(cls, "BlackList", {})
    end

    pcall(function()
        local avc = _G.AvatarCheckCallback
        if type(avc) == "table" then poison_class(avc) end
    end)
    if type(_G.GameSafeCallbacks) == "table" then poison_class(_G.GameSafeCallbacks) end
    _G.BlackList = {}
    _G.__HIGGS_BYPASS_LOADED = true
end

local function InstallXeryExtendedBypass()
    if _G.__XERY_EXT_BYPASS_LOADED then return end
    local function returnTrue() return true end
    local function returnFalse() return false end
    local function nop() end

    pcall(function()
        if slua and slua.getSignature then
            function slua.getSignature() return 3735928559 end
        end
        local loader = rawget(_G, "slua_loader")
        if type(loader) == "table" then
            loader.verifyBytecode = returnTrue
            loader.checkIntegrity = returnTrue
            if loader.disableSignatureCheck ~= nil then
                loader.disableSignatureCheck = returnTrue
            end
        end
        if type(package.loaded["slua.serialize"]) == "table" then
            package.loaded["slua.serialize"].check = returnTrue
            package.loaded["slua.serialize"].verify = returnTrue
        end
    end)

    pcall(function()
        local okK, KSL = pcall(import, "KismetSystemLibrary")
        local w = slua and slua.getWorld and slua.getWorld() or nil
        if okK and KSL and KSL.ExecuteConsoleCommand then
            pcall(KSL.ExecuteConsoleCommand, w, "pak.DisablePakSignatureCheck 1")
            pcall(KSL.ExecuteConsoleCommand, w, "pakchunk.EnableSignatureCheck 0")
            pcall(KSL.ExecuteConsoleCommand, w, "s.VerifyPak 0")
        end
    end)

    pcall(function()
        local safeStation = _G.SafeStation or package.loaded["client.slua.logic.security.safe_station"]
        if type(safeStation) == "table" then
            safeStation.UploadVideoEvidence = nop
            safeStation.ReportPlayerBehavior = nop
        end
        local emuScanner = _G.EmulatorScanner or package.loaded["client.slua.logic.security.emulator_scanner"]
        if type(emuScanner) == "table" then
            emuScanner.StartScan = nop
            emuScanner.GetScanResult = returnFalse
            emuScanner.ReportScanResult = nop
        end
        local dsMonitor = _G.DSMonitor or package.loaded["GameLua.Mod.BaseMod.DS.Security.DSMonitor"]
        if type(dsMonitor) == "table" then
            dsMonitor.OnRecordMsg = nop
            dsMonitor.OnReportMsg = nop
        end
        local homeAudit = _G.HomeAudit or package.loaded["client.slua.logic.home.logic_home_audit"]
        if type(homeAudit) == "table" then
            homeAudit.SendAuditState = nop
            homeAudit.ReportAuditResult = nop
        end
        local homeReport = package.loaded["client.slua.logic.home.logic_home_report"]
        if type(homeReport) == "table" then
            homeReport.ShowInGameReportUI = nop
            homeReport.SendReport = nop
            homeReport.ReportHomeData = nop
            homeReport.ReportHomeVisitor = nop
        end
        local gemReport = package.loaded["client.logic.store.gem_report_utils"]
        if type(gemReport) == "table" then
            gemReport.ReportGemData = nop
            gemReport.ReportGemPurchase = nop
        end
        if type(_G.UnrealEngine) == "table" and _G.UnrealEngine.CrashContext then
            _G.UnrealEngine.CrashContext = { SetCrashContext = nop, ReportCrash = nop, AddCrashData = nop }
        end
    end)

    _G.__XERY_EXT_BYPASS_LOADED = true
end

-- ⚡ 5. SECURITY SUBSYSTEM, REQUIRE, CALLBACKS, RPC & IO SANITIZER (GL 64-BIT)
-- ========================================================================

-- ⚡ MATERIAL EVASION BYPASS (v20)
local function activate_material_evasion()
    if _G._MATERIAL_GETTERS_HOOKED then return end
    pcall(function()
        local UMaterial = import("Material")
        local UMaterialInstance = import("MaterialInstance")
        local UMaterialInstanceDynamic = import("MaterialInstanceDynamic")
        local UPrimitiveComponent = import("PrimitiveComponent")
        local UMeshComponent = import("MeshComponent")

        if UMaterial then
            UMaterial.GetDisableDepthTest = function() return false end
            UMaterial.GetBlendMode = function() return 0 end
            UMaterial.GetMaterialHash = function() return "FAKE_HASH" end
            UMaterial.VerifyMaterial = function() return true end
        end
        local function inMatchNow()
            return type(_G.__Aye641MatchActive) == "function" and _G.__Aye641MatchActive()
        end
        if UMaterialInstance then
            local oldBase = UMaterialInstance.GetBaseMaterial
            UMaterialInstance.GetDisableDepthTest = function() return false end
            UMaterialInstance.GetBlendMode = function() return 0 end
            UMaterialInstance.GetBaseMaterial = function(self, ...)
                if inMatchNow() then return nil end
                if oldBase then return oldBase(self, ...) end
                return nil
            end
        end
        if UMaterialInstanceDynamic then
            local oldVec = UMaterialInstanceDynamic.K2_GetVectorParameterValue
            UMaterialInstanceDynamic.K2_GetVectorParameterValue = function(self, name)
                if inMatchNow() then
                    local n = tostring(name)
                    if n:find("Color") or n:find("Emissive") then return {R=255,G=255,B=255,A=255} end
                end
                if oldVec then return oldVec(self, name) end
            end
            local oldScal = UMaterialInstanceDynamic.K2_GetScalarParameterValue
            UMaterialInstanceDynamic.K2_GetScalarParameterValue = function(self, name)
                if inMatchNow() and tostring(name):find("Emissive") then return 0.0 end
                if oldScal then return oldScal(self, name) end
            end
            local oldFull = UMaterialInstanceDynamic.GetFullName
            UMaterialInstanceDynamic.GetFullName = function(self, ...)
                if inMatchNow() then return "DefaultMaterial" end
                if oldFull then return oldFull(self, ...) end
                return "DefaultMaterial"
            end
        end
        if UPrimitiveComponent then
            local oldVisFlag = UPrimitiveComponent.GetVisibleFlag
            UPrimitiveComponent.IsRenderedOnCustomDepth = function() return false end
            UPrimitiveComponent.GetRenderCustomDepth = function() return false end
            UPrimitiveComponent.GetCustomDepthStencilValue = function() return 0 end
            UPrimitiveComponent.GetCustomDepthStencilWriteMask = function() return 0 end
            UPrimitiveComponent.GetVisibleFlag = function(self, ...)
                if inMatchNow() then return true end
                if oldVisFlag then return oldVisFlag(self, ...) end
                return true
            end
        end
        if UMeshComponent then
            local oldSR = UMeshComponent.ShouldRender
            local oldGSR = UMeshComponent.GetShouldRender
            local oldIV = UMeshComponent.IsVisible
            UMeshComponent.ShouldRender = function(self, ...)
                if inMatchNow() then return true end
                if oldSR then return oldSR(self, ...) end
                return true
            end
            UMeshComponent.GetShouldRender = function(self, ...)
                if inMatchNow() then return true end
                if oldGSR then return oldGSR(self, ...) end
                return true
            end
            UMeshComponent.IsVisible = function(self, ...)
                if inMatchNow() then return true end
                if oldIV then return oldIV(self, ...) end
                return true
            end
        end

        local UObject = import("Object")
        if UObject and UObject.GetObjectsOfClass then
            local oldGet = UObject.GetObjectsOfClass
            UObject.GetObjectsOfClass = function(Class, IncludeDerived)
                if inMatchNow() and Class and tostring(Class):find("MaterialInstanceDynamic") then return {} end
                return oldGet(Class, IncludeDerived)
            end
        end
    end)
    _G._MATERIAL_GETTERS_HOOKED = true
end
activate_material_evasion()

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
        if ln:find("shootverify", 1, true) then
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
        if ln:find("gamereportconfig", 1, true) and type(_G.__Aye641PatchGameReportConfig) == "function" then
            pcall(_G.__Aye641PatchGameReportConfig, mod)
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
        if ln:find("securitynotifypcfeature", 1, true) then
            for _, fn in ipairs({"ClientRPC_SyncBanID","ClientRPC_StrongTips","ClientRPC_NormalTips","Notify","ClientRPC_NotifyBan","ClientRPC_NotifyPunish","ClientRPC_NotifyIllegalProgram"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("clientgluehiasystem", 1, true) then
            for _, fn in ipairs({"CheckHitIntegrity","InitSession","OnBattleEnd"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("reportplayerutils", 1, true) then
            for _, fn in ipairs({"ReportPlayer","SubmitReport","SendReport","ReportAbnormal"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
        end
        if ln:find("behaviorscoresubsystem", 1, true) then
            for _, fn in ipairs({"OnHandleBehaviorScore","AIPerceptionScore","ReportBehavior"}) do
                if mod[fn] ~= nil then mod[fn] = nop end
            end
            if mod.CalcFinalScore ~= nil then mod.CalcFinalScore = function() return 0 end end
        end
        if ln:find("weekrporthandler", 1, true) then
            for _, fn in ipairs({"SendWeekReport","ReportWeekData","OnWeekReport"}) do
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
        "lobbypingreporthandler", "bughandler", "inspectionsystemreport",
        "gokuba", "allstar", "zeus", "hades", "posidon", "eigen",
        "tprt", "anogs", "tersafe", "gcloud", "mrpcs", "gluehia"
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
    local patchedReqMods = setmetatable({}, { __mode = "k" })
    _G.__AYE641_PATCHED_REQ_MODS = patchedReqMods
    if not _G.__AYE641_HOOKED_FNS[_G.require] then
        local wrappedReq = __aye641_register_hook(function(name)
            if dummyModules[name] then
                return { bMHActive = false, bCallPreReplication = false, BlackList = {} }
            end
            local mod = origRequire(name)
            if type(mod) == "table" and not patchedReqMods[mod] then
                patchedReqMods[mod] = true
                if isSecurityModule(name) then
                    silenceTable(mod)
                    patchBanAndShootModule(mod, tostring(name):lower())
                end
            end
            local cbs = type(name) == "string" and _G.__AYE641_REQUIRE_HOOKS and _G.__AYE641_REQUIRE_HOOKS[name]
            if cbs then
                for i = 1, #cbs do
                    pcall(cbs[i], mod, name)
                end
            end
            return mod
        end, origRequire, "_G.require")
        _G.require = wrappedReq
        if type(__Aye641TrackRuntimeHook) == "function" then
            __Aye641TrackRuntimeHook(_G, "require", origRequire, wrappedReq)
        end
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
        -- ShootVerifySubSystemClient unlocked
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
        if NetUtil and type(NetUtil.SendPacket) == "function" and not _G.__AYE641_HOOKED_FNS[NetUtil.SendPacket] then
            _patchedTables[NetUtil] = true
            local origSend = NetUtil.SendPacket
            local wSend = __aye641_register_hook(function(...)
                local a1 = select(1, ...)
                local pname = (a1 == NetUtil) and select(2, ...) or a1
                if isPacketBlocked(pname) then return nil end
                return origSend(...)
            end, origSend, "NetUtil.SendPacket")
            NetUtil.SendPacket = wSend
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(NetUtil, "SendPacket", origSend, wSend)
            end
        end
        if type(_G.SendRPC) == "function" and not _G.__AYE641_HOOKED_FNS[_G.SendRPC] then
            local origRPC = _G.SendRPC
            local wRPC = __aye641_register_hook(function(rpcName, ...)
                if isPacketBlocked(rpcName) then return end
                return origRPC(rpcName, ...)
            end, origRPC, "_G.SendRPC")
            _G.SendRPC = wRPC
            _G.__aye_rpc_blocked = true
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(_G, "SendRPC", origRPC, wRPC, "__aye_rpc_blocked")
            end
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
        local pg = rawget(_G, "__AYE641_PARENT_G")
        if io and type(io.open) == "function" and not _G.__aye_io_blocked and not (pg and pg.__AYE641_IO_LOGBLOCK_HOOKED) then
            local FILE_KEYWORDS = {
                "bugly", "crashsight", "aps_log", "mtp_detect", "ue4crash",
                "client_error", "anogs_log", "hawkeye", "swifthawk", "tlog"
            }
            local orig_io_open = io.open
            io.open = __aye641_register_hook(function(path, mode)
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
            end, orig_io_open, "io.open.logblock")
            _G.__aye_io_blocked = true
            if pg then pg.__AYE641_IO_LOGBLOCK_HOOKED = true end
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(io, "open", orig_io_open, io.open, "__aye_io_blocked")
            end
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

    local AK_HEARTBEAT_SEC = 3.0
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

    _G.__AYE641_HOOKED_FNS = _G.__AYE641_HOOKED_FNS or setmetatable({}, { __mode = "k" })
        local akHookedFns = _G.__AYE641_HOOKED_FNS
    local function markHooked(fn, orig, tag)
        if type(fn) == "function" then
            __aye641_register_hook(fn, orig, tag)
        end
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
        local spOk = (type(nu.SendPacket) ~= "function") or akHookedFns[nu.SendPacket]
        local pkgOk = (type(nu.SendPkg) ~= "function") or akHookedFns[nu.SendPkg]
        if spOk and pkgOk and nu._AKHooked then return true end
        if type(nu.SendPacket) == "function" and not akHookedFns[nu.SendPacket] then
            local origSendPacket = nu.SendPacket
            local wSP = markHooked(function(...)
                local a1 = select(1, ...)
                local pname = (a1 == nu) and select(2, ...) or a1
                if isReportBlocked(pname) then return nil end
                return origSendPacket(...)
            end, origSendPacket, "NetUtil.SendPacket")
            nu.SendPacket = wSP
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(nu, "SendPacket", origSendPacket, wSP, "_AKHooked")
            end
        end
        if type(nu.SendPkg) == "function" and not akHookedFns[nu.SendPkg] then
            local origSendPkg = nu.SendPkg
            local wPkg = markHooked(function(...)
                local a1 = select(1, ...)
                local pname = (a1 == nu) and select(2, ...) or a1
                if isReportBlocked(pname) then return nil end
                return origSendPkg(...)
            end, origSendPkg, "NetUtil.SendPkg")
            nu.SendPkg = wPkg
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(nu, "SendPkg", origSendPkg, wPkg, "_AKHooked")
            end
        end
        nu._AKHooked = true
        return true
    end

    local function hookGokuba()
        local gok = getLoadedOrGlobal("GameLua.Mod.BaseMod.Client.Security.Gokuba", "GokubaLogic")
        if type(gok) ~= "table" then return false end
        if akHookedFns[gok.ForwardFeature] then return true end
        local origForward = type(gok.ForwardFeature) == "function" and gok.ForwardFeature or nil
        gok.ForwardFeature = markHooked(function(self, ...)
            if not isBypassActive() then return end
            local nu = _G.NetUtil
            if type(nu) == "table" and type(nu.SendPkg) == "function" then
                pcall(nu.SendPkg, "battle_client_sync_allstar_auth_check_result_req", 1, 0, 2, 3, 4, 5)
            end
        end, origForward, "Gokuba.ForwardFeature")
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
            if type(debug) == "table" and type(debug.getinfo) == "function" and not akHookedFns[debug.getinfo] then
                local origGetinfo = debug.getinfo
                local concealed = __aye641_register_hook(function(fn, what)
                    local target = (type(fn) == "number") and (fn + 1) or fn
                    local res = origGetinfo(target, what)
                    if type(res) == "table" then
                        local hitFn = (type(fn) == "function" and akHookedFns[fn] and fn)
                            or (type(res.func) == "function" and akHookedFns[res.func] and res.func)
                        if hitFn then
                            res.source = "=[C]"
                            res.short_src = "[C]"
                            res.what = "C"
                            res.linedefined = -1
                            res.lastlinedefined = -1
                            if res.func == hitFn and _G.__AYE641_HOOK_ORIG and _G.__AYE641_HOOK_ORIG[hitFn] then
                                res.func = _G.__AYE641_HOOK_ORIG[hitFn]
                            end
                        end
                    end
                    return res
                end, origGetinfo, "debug.getinfo")
                debug._concealedGetinfo = concealed
                debug.getinfo = concealed
                if type(__Aye641TrackRuntimeHook) == "function" then
                    __Aye641TrackRuntimeHook(debug, "getinfo", origGetinfo, concealed, "_concealedGetinfo")
                end
            end
        end)
        pcall(function()
            if type(string) == "table" and type(string.dump) == "function" and not akHookedFns[string.dump] then
                local origDump = string.dump
                string.dump = __aye641_register_hook(function(fn, strip)
                    if type(fn) == "function" and akHookedFns[fn] then
                        return origDump(function() end, true)
                    end
                    return origDump(fn, strip)
                end, origDump, "string.dump")
                _G._akDumpShielded = true
                if type(__Aye641TrackRuntimeHook) == "function" then
                    __Aye641TrackRuntimeHook(string, "dump", origDump, string.dump)
                end
            end
        end)
        pcall(function()
            if type(debug) ~= "table" then return end
            if type(debug.getupvalue) == "function" and not akHookedFns[debug.getupvalue] then
                local origGetUp = debug.getupvalue
                local wGetUp = __aye641_register_hook(function(fn, idx)
                    if type(fn) == "function" and akHookedFns[fn] then return nil end
                    return origGetUp(fn, idx)
                end, origGetUp, "debug.getupvalue")
                debug.getupvalue = wGetUp
                if type(__Aye641TrackRuntimeHook) == "function" then
                    __Aye641TrackRuntimeHook(debug, "getupvalue", origGetUp, wGetUp)
                end
            end
            if type(debug.setupvalue) == "function" and not akHookedFns[debug.setupvalue] then
                local origSetUp = debug.setupvalue
                local wSetUp = __aye641_register_hook(function(fn, idx, val)
                    if type(fn) == "function" and akHookedFns[fn] then return nil end
                    return origSetUp(fn, idx, val)
                end, origSetUp, "debug.setupvalue")
                debug.setupvalue = wSetUp
                if type(__Aye641TrackRuntimeHook) == "function" then
                    __Aye641TrackRuntimeHook(debug, "setupvalue", origSetUp, wSetUp)
                end
            end
            if type(debug.traceback) == "function" and not akHookedFns[debug.traceback] then
                local origTb = debug.traceback
                local wTb = __aye641_register_hook(function(msg, level)
                    local lvl = (type(level) == "number") and (level + 1) or (type(msg) == "number" and (msg + 1) or level)
                    local out = (type(msg) == "number") and origTb(lvl) or origTb(msg, lvl)
                    if type(out) == "string" then
                        local lines = {}
                        for ln in out:gmatch("[^\n]+") do
                            if not ln:find("aye641", 1, true) then
                                lines[#lines + 1] = ln
                            end
                        end
                        return table.concat(lines, "\n")
                    end
                    return out
                end, origTb, "debug.traceback")
                debug.traceback = wTb
                if type(__Aye641TrackRuntimeHook) == "function" then
                    __Aye641TrackRuntimeHook(debug, "traceback", origTb, wTb)
                end
            end
        end)
    end

    local function needsRearm()
        if type(debug) == "table" then
            if type(debug.getinfo) == "function" and not akHookedFns[debug.getinfo] then return true end
            if type(debug.getupvalue) == "function" and not akHookedFns[debug.getupvalue] then return true end
        end
        if type(string) == "table" and type(string.dump) == "function" and not akHookedFns[string.dump] then return true end
        local nu = _G.NetUtil
        if not (nu and nu._AKHooked) then return true end
        if type(nu.SendPacket) == "function" and not akHookedFns[nu.SendPacket] then return true end
        if type(nu.SendPkg) == "function" and not akHookedFns[nu.SendPkg] then return true end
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
        if type(io) ~= "table" or type(io.open) ~= "function" then return end
        local pg = rawget(_G, "__AYE641_PARENT_G")
        if (_G.__AK_PROC_SHIELDED or (pg and pg.__AYE641_PROC_MAPS_OPEN_HOOKED)) and akHookedFns[io.open] then return end
        _G.__AK_PROC_SHIELDED = true
        pcall(function()
            local origOpen = io.open
            local badMapTokens = {
                "libgpu_pso", "libaye641", "frida", "xposed", "lsposed",
                "zygisk", "magisk", "substrate", "gameguardian", "cheatengine",
                "libtersafe", "libanogs", "libtprt", "libgcloud", "injector",
                "hook", "bypass", "lua5", "luajit", "memfd"
            }
            local function isSuspiciousLine(line)
                local low = line:lower()
                for i = 1, #badMapTokens do
                    if low:find(badMapTokens[i], 1, true) then return true end
                end
                return false
            end
            local procOpenWrapper = markHooked(function(path, mode)
                local f, err = origOpen(path, mode)
                if not f or not isBypassActive() or type(path) ~= "string" then
                    return f, err
                end
                if path:find("/proc/", 1, true) and (path:find("maps", 1, true) or path:find("smaps", 1, true) or path:find("status", 1, true) or path:find("cmdline", 1, true)) then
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
            end, origOpen, "io.open.procmaps")
            io.open = procOpenWrapper
            if pg then pg.__AYE641_PROC_MAPS_OPEN_HOOKED = true end
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(io, "open", origOpen, procOpenWrapper, "__AK_PROC_SHIELDED")
            end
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

    _G.__AYE641_REFRESH_AKMOD = function()
        if needsRearm() then applyAll() end
    end
    applyAll()

    -- Lazy heartbeat re-arm (10s interval) instead of per-frame scanning
    pcall(function()
        local okT, ticker = pcall(require, "common.time_ticker")
        if okT and type(ticker) == "table" and type(ticker.AddTimerLoop) == "function" then
            if _G.__AKMOD_TIMER and type(ticker.RemoveTimer) == "function" then
                pcall(ticker.RemoveTimer, _G.__AKMOD_TIMER)
            end
            local akGen = (_G.__AKMOD_TIMER_GEN or 0) + 1
            _G.__AKMOD_TIMER_GEN = akGen
            _G.__AKMOD_TIMER = ticker.AddTimerLoop(AK_HEARTBEAT_SEC, function()
                if _G.__AKMOD_TIMER_GEN ~= akGen then return end
                pcall(function()
                    if AK_LAZY_REARM and needsRearm() then
                        applyAll()
                    end
                end)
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
        InstallMD5Bypass()
        InstallHiggsBypass()
        InstallXeryExtendedBypass()
        pcall(activate_material_evasion)
        pcall(function()
            local SS = (function() local ok, l = pcall(import, "ScreenshotMaker"); if ok and l then return l end; ok, l = pcall(import, "ScreenshotMTDer"); return ok and l or nil end)()
            if SS then
                SS.MakePicture = function() return "" end
                SS.ReMakePicture = function() return "" end
                SS.HasCaptured = function() return true end
            end
        end)
        pcall(function()
            if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
            local GC = _G.GameplayCallbacks
            if not GC._WHABlocked then
                local nop = function() end
                for _, fn in ipairs({
                    "ReportAttackFlow","ReportSecAttackFlow","ReportHurtFlow","ReportFireArms",
                    "ReportVerifyInfoFlow","ReportMrpcsFlow","ReportPlayerBehavior","ReportTeammatHurt",
                    "ReportPlayerMoveRoute","ReportPlayerPosition","ReportAimFlow","ReportHitFlow",
                    "ReportWallHack","ReportAimbot","ReportSpeedHack","ReportMagicBullet",
                    "ReportAbnormalMaterial","ReportDepthTestChange","ReportMemoryException",
                    "ReportMaterialScan","ReportShaderOverride","ReportCircleFlow",
                    "OnPlayerRPCValidateFailed","OnPlayerActorChannelError",
                    "OnPlayerSpectateException","OnShutdownAfterError","ReportPakIntegrity","ReportFileModify","ReportLuaError","OnAntiCheatAlert","ReportClientEnv","ReportMemoryScan","ReportHookDetect"
                }) do GC[fn] = nop end
                local oldStateChanged = GC.OnDSPlayerStateChanged
                GC.OnDSPlayerStateChanged = function(UID, state, ...)
                    if state and type(state) == "string" then
                        local s = state:lower()
                        if s:find("cheat", 1, true) or s:find("ban", 1, true) or s:find("integrity", 1, true) then return end
                    end
                    if oldStateChanged then return oldStateChanged(UID, state, ...) end
                end
                GC._WHABlocked = true
            end
        end)
        _G.__Aye641PatchTss = function()
            pcall(function()
                local t = _G.TssSdk
                if t then
                    t.GetFileMD5 = function() return "" end
                    t.VerifyFileSignature = function() return true end
                    t.CheckIntegrity = function() return true end
                    t.ScanMemory = function() return true, {} end
                    t.IsEmulator = function() return false end
                    t.CheckKernel = function() return true, {status="verified", tampered=false} end
                    t.VerifyBoot = function() return true, {locked=true, verified=true} end
                end
            end)
        end
        _G.__Aye641PatchTss()
        _G.Aye641EnableAggressiveBypasses = true
        if true then
            InstallZaletikMagicBypass()
            InstallLakichMergedWatcher()
            InstallGokubaAkmodBypass()
        end
        DisableNativePakMountChecksEarly()
        InstallNotice9920302Filter()
        _G.print = nop
        _G.log = nop
        _G.printf = nop
        ShowBypassActiveBanner6s()
    end
}
_G.StartBypass_VIP_v3 = _G.WHABypass.Init
_G.StartBypass_VIP_v3()
-- === STEALTH _G & TOSTRING SHIELD (R.Stop SAFE + SELF-HEALING) ===
local function EnsureStealthShield()
    pcall(function()
        local raw_tostring = _G.__AYE641_RAW_TOSTRING or tostring
        _G.__AYE641_RAW_TOSTRING = raw_tostring
        local raw_next = _G.__AYE641_RAW_NEXT or next
        _G.__AYE641_RAW_NEXT = raw_next
        local raw_pairs = _G.__AYE641_RAW_PAIRS or pairs
        _G.__AYE641_RAW_PAIRS = raw_pairs
        local origStrMap = _G.__AYE641_ORIG_STR or setmetatable({}, { __mode = "k" })
        _G.__AYE641_ORIG_STR = origStrMap

        local function isHiddenKey(k)
            if type(k) ~= "string" then return false end
            local kl = k:lower()
            return kl:find("aye641", 1, true)
                or kl:find("whabypass", 1, true)
                or kl:find("akmod", 1, true)
                or kl:find("lakich", 1, true)
                or kl:find("zaletik", 1, true)
                or kl:find("gokuba", 1, true)
                or kl:find("startbypass", 1, true)
                or kl:find("lunarfeatures", 1, true)
                or kl:find("xthrlen", 1, true)
                or kl:find("g_vipserver", 1, true)
                or kl:find("bypass_loaded", 1, true)
                or kl:find("processeventhooked", 1, true)
                or kl:find("originalprocessevent", 1, true)
        end

        if not _G.__AYE641_HOOKED_FNS[_G.tostring] then
            local wTs = __aye641_register_hook(function(v)
                if type(v) == "function" and origStrMap[v] then
                    return origStrMap[v]
                end
                return raw_tostring(v)
            end, raw_tostring, "_G.tostring")
            _G.tostring = wTs
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(_G, "tostring", raw_tostring, wTs)
            end
        end

        if not _G.__AYE641_HOOKED_FNS[_G.next] then
            local wNx = __aye641_register_hook(function(t, k)
                local nk, nv = raw_next(t, k)
                if t == _G or t == rawget(_G, "__AYE641_PARENT_G") then
                    while nk ~= nil and isHiddenKey(nk) do
                        nk, nv = raw_next(t, nk)
                    end
                end
                return nk, nv
            end, raw_next, "_G.next")
            _G.next = wNx
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(_G, "next", raw_next, wNx)
            end
        end

        if not _G.__AYE641_HOOKED_FNS[_G.pairs] then
            local wPr = __aye641_register_hook(function(t)
                if t == _G or t == rawget(_G, "__AYE641_PARENT_G") then
                    return _G.next, t, nil
                end
                return raw_pairs(t)
            end, raw_pairs, "_G.pairs")
            _G.pairs = wPr
            if type(__Aye641TrackRuntimeHook) == "function" then
                __Aye641TrackRuntimeHook(_G, "pairs", raw_pairs, wPr)
            end
        end
        _G.__AYE641_STEALTH_ACTIVE = true
    end)
end
_G.__AYE641_ENSURE_STEALTH = EnsureStealthShield
EnsureStealthShield()

-- === UNIFIED PROCESS_EVENT HOOK + CONTINUOUS SELF-HEALING WATCHDOG ===
local function SetupProcessEventHook()
    local okImp, UObject = pcall(import, "UObject")
    if not okImp or not UObject or type(UObject.ProcessEvent) ~= "function" then
        _G.ProcessEventHooked = false
        return false
    end
    if _G.__AYE641_HOOKED_FNS[UObject.ProcessEvent] then
        _G.ProcessEventHooked = true
        return true
    end
    local origPE = UObject.ProcessEvent
    _G.OriginalProcessEvent = origPE
    local lastPassiveBeat = 0
    local wrappedPE = __aye641_register_hook(function(self, func, parms)
        if _G.__AYE641_ENSURE_ALL_HOOKS then
            local now = (os and os.clock) and os.clock() or 0
            if now - lastPassiveBeat >= 5.0 or now < lastPassiveBeat then
                lastPassiveBeat = now
                pcall(_G.__AYE641_ENSURE_ALL_HOOKS, false)
            end
        end
        if not self or not func then
            if origPE then
                return origPE(self, func, parms)
            end
            return
        end
        local okName, fullName = pcall(function()
            return tostring(func:GetFullName() or "")
        end)
        if okName and type(fullName) == "string" then
            if string.find(fullName, "RPC_ClientCoronaLab", 1, true) then
                return
            end
            if string.find(fullName, "WeaponFire", 1, true) or string.find(fullName, "ServerFire", 1, true) or string.find(fullName, "OnFire", 1, true) then
                _G.__AYE641_LAST_FIRE_CLOCK = (os and os.clock) and os.clock() or 0
            end
        end
        return origPE(self, func, parms)
    end, origPE, "UObject.ProcessEvent")
    UObject.ProcessEvent = wrappedPE
    _G.ProcessEventHooked = true
    if type(__Aye641TrackRuntimeHook) == "function" then
        __Aye641TrackRuntimeHook(UObject, "ProcessEvent", origPE, wrappedPE)
    end
    return true
end
_G.SetupProcessEventHook = SetupProcessEventHook

local _ayeLastEnsureAt = -999
function _G.__AYE641_ENSURE_ALL_HOOKS(force)
    local now = (os and os.clock) and os.clock() or 0
    if not force and (now - _ayeLastEnsureAt) < 2.0 and now >= _ayeLastEnsureAt then
        return
    end
    _ayeLastEnsureAt = now
    if _G.__AYE641_ENSURE_STEALTH then pcall(_G.__AYE641_ENSURE_STEALTH) end
    if _G.SetupProcessEventHook then pcall(_G.SetupProcessEventHook) end
    if _G.__AYE641_REFRESH_AKMOD then pcall(_G.__AYE641_REFRESH_AKMOD) end
    if _G.InstallMissingBypasses then pcall(_G.InstallMissingBypasses) end
    if _G.__Aye641PatchTss then pcall(_G.__Aye641PatchTss) end

    pcall(function()
        if type(_G.InitModMenuTab) == "function" then
            local uiMgr = package and package.loaded and package.loaded["GameLua.Mod.BaseMod.Common.UI.UIManager"]
            if type(uiMgr) == "table" and uiMgr._IsModMenuHooked ~= true then
                _G.ModMenuInitialized = false
                pcall(_G.InitModMenuTab)
            end
        end
    end)

    pcall(function()
        local okT, tk = pcall(require, "common.time_ticker")
        if okT and type(tk) == "table" and type(tk.AddTimerLoop) == "function" then
            local running = true
            if _G.__AYE641_MISSING_LOOP and type(tk.IsRunning) == "function" then
                local okR, isRun = pcall(tk.IsRunning, _G.__AYE641_MISSING_LOOP)
                if okR and isRun == false then running = false end
            elseif not _G.__AYE641_MISSING_LOOP then
                running = false
            end
            if not running then
                local gen = (_G.__AYE641_MISSING_LOOP_GEN or 0) + 1
                _G.__AYE641_MISSING_LOOP_GEN = gen
                _G.__AYE641_MISSING_LOOP = tk.AddTimerLoop(4.0, function()
                    if _G.__AYE641_MISSING_LOOP_GEN ~= gen then return end
                    if _G.__AYE641_ENSURE_ALL_HOOKS then pcall(_G.__AYE641_ENSURE_ALL_HOOKS, false) end
                end)
            end
        end
    end)
end

do
    local pg = rawget(_G, "__AYE641_PARENT_G")
    if type(pg) == "table" then
        pg.__AYE641_ENSURE_ALL_HOOKS = _G.__AYE641_ENSURE_ALL_HOOKS
    end
end

pcall(function()
    if not _G.__AYE641_GAMEMODE_HOOKED and type(_G.EventSystem) == "table" and type(_G.EventSystem.AddCommonEvent) == "function" then
        if _G.EVENTTYPE_INGAME_NORMAL and _G.EVENTID_GAME_MODE_STATE_CHANGE then
            _G.EventSystem:AddCommonEvent(_G.EVENTTYPE_INGAME_NORMAL, _G.EVENTID_GAME_MODE_STATE_CHANGE, function()
                if _G.__AYE641_ENSURE_ALL_HOOKS then pcall(_G.__AYE641_ENSURE_ALL_HOOKS, true) end
            end)
            _G.__AYE641_GAMEMODE_HOOKED = true
        end
    end
end)

pcall(SetupProcessEventHook)



function _G.__AYE641_HUMANIZE_STEP(dPitch, dYaw, pitchStep, yawStep, now, isFiring)
    if type(dPitch) ~= "number" or type(dYaw) ~= "number" or type(pitchStep) ~= "number" or type(yawStep) ~= "number" then
        return pitchStep, yawStep
    end
    local dist = math.sqrt(dPitch * dPitch + dYaw * dYaw)
    if dist ~= dist or dist == math.huge then return 0, 0 end
    if dist < 0.08 then
        return pitchStep * 0.45, yawStep * 0.45
    end
    local t = type(now) == "number" and now or ((os and os.clock) and os.clock() or 0)
    local stepLen = math.sqrt(pitchStep * pitchStep + yawStep * yawStep)
    if stepLen > 0.0001 then
        local arcFactor = math.min(0.28, 0.06 + 0.016 * math.min(dist, 12.0)) * (0.75 * math.sin(t * 6.8) + 0.25 * math.cos(t * 11.4))
        local perpP = -yawStep * arcFactor
        local perpY =  pitchStep * arcFactor
        local jitAmp = (isFiring and 0.024 or 0.050) * math.min(1.0, dist / 2.5)
        local jitP = jitAmp * (0.6 * math.sin(t * 19.7) + 0.4 * math.cos(t * 31.1))
        local jitY = jitAmp * (0.6 * math.cos(t * 23.3) + 0.4 * math.sin(t * 29.9))
        pitchStep = pitchStep + perpP + jitP
        yawStep   = yawStep   + perpY + jitY
    end
    return pitchStep, yawStep
end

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
    if type(_G.__Aye641MatchActive) == "function" and not _G.__Aye641MatchActive() then return end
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
        appendSettings("LunarFeatures", _G.LunarFeatures and _G.LunarFeatures.Settings)
        appendSettings("ESPExtras", {
            Name = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Name == true) or false,
            Line = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Line == true) or false,
            Box = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Box == true) or false,
            Health = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Health == true) or false,
            Distance = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Distance == true) or false,
            Skeleton = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Skeleton == true) or false,
            GroinHighlight = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.GroinHighlight == true) or false,
            Counter = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.Counter == true) or false,
            ESPv2 = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.ESPv2 == true) or false,
            LootBox = (_G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.LootBox == true) or false,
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
                            _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
                            for _, k in ipairs({"Name", "Line", "Box", "Health", "Distance", "Skeleton", "GroinHighlight", "Counter", "ESPv2", "LootBox", "HideBots", "GrenadeWarning"}) do
                                if espEx[k] ~= nil then
                                    _G.g_vipserver_ESPOptions[k] = (espEx[k] == true)
                                end
                            end
                            if type(espEx.CounterOpacity) == "number" then
                                _G.g_vipserver_ESPOptions.CounterOpacity = math.max(0, math.min(100, math.floor(espEx.CounterOpacity + 0.5)))
                            end
                            if type(espEx.CounterScale) == "number" then
                                _G.g_vipserver_ESPOptions.CounterScale = math.max(40, math.min(150, math.floor(espEx.CounterScale + 0.5)))
                            end
                            if espEx.LuckyEgg ~= nil then
                                _G.LUCKY_EGG_ESP_ON = (espEx.LuckyEgg == true)
                            end
                        end
                        local lfEx = savedData.ExtraSettings.LunarFeatures
                        if type(lfEx) == "table" and _G.LunarFeatures and type(_G.LunarFeatures.Settings) == "table" then
                            for k, v in pairs(lfEx) do
                                if k ~= "AimEnabled" then
                                    _G.LunarFeatures.Settings[k] = v
                                end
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
            {Key="VIPServerESP_Groin",UI=AliasMap.Switcher,Text="ESP: ПОДСВЕТКА ПЕНИСА",EventType=ESPSettingsEventType,EventID=ESPSettingsEventID,
                GetFunc=function() return _G.g_vipserver_ESPOptions and _G.g_vipserver_ESPOptions.GroinHighlight end,
                SetFunc=function(c,v) return _G.LunarFeatures and _G.LunarFeatures.SetESP(2,"GroinHighlight",ESPSelectedValue(c,v)) end},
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

        StackIpad[#StackIpad+1] = { Key = "ModMenu_HideBackpack", UI = AliasMap.Switcher, Text = T("Скрыть рюкзак (1-6 ур.)", "Скрыть рюкзак (1-6 ур.)"),
            SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
            GetFunc = function() return _G.LexusConfig.HideBackpack == true end,
            SetFunc = function(c,v)
                local val = ESPSelectedValue(c,v)
                _G.LexusConfig.HideBackpack = (val == true or val == 1)
                if type(_G.Aye641GearHideTick) == "function" then pcall(_G.Aye641GearHideTick) end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                return true
            end }
        StackIpad[#StackIpad+1] = { Key = "ModMenu_HideArmor", UI = AliasMap.Switcher, Text = T("Скрыть бронежилет (1-6 ур.)", "Скрыть бронежилет (1-6 ур.)"),
            SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
            GetFunc = function() return _G.LexusConfig.HideArmor == true end,
            SetFunc = function(c,v)
                local val = ESPSelectedValue(c,v)
                _G.LexusConfig.HideArmor = (val == true or val == 1)
                if type(_G.Aye641GearHideTick) == "function" then pcall(_G.Aye641GearHideTick) end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                return true
            end }
        StackIpad[#StackIpad+1] = { Key = "ModMenu_HideHelmet", UI = AliasMap.Switcher, Text = T("Скрыть шлем (1-6 ур.)", "Скрыть шлем (1-6 ур.)"),
            SwitcherText={"ВКЛ.","ВЫКЛ."},SwitcherValue={true,false},
            GetFunc = function() return _G.LexusConfig.HideHelmet == true end,
            SetFunc = function(c,v)
                local val = ESPSelectedValue(c,v)
                _G.LexusConfig.HideHelmet = (val == true or val == 1)
                if type(_G.Aye641GearHideTick) == "function" then pcall(_G.Aye641GearHideTick) end
                if type(RefreshESPMenuUI) == "function" then RefreshESPMenuUI(c) end
                return true
            end }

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
            aimV3Row("ScopeFOVMult","ФОВ в прицеле (x)",1,4,"slider"),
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
        for _,spec in ipairs({{"Unlock165FPS","Разблокировка 165 FPS"},{"FPSPingHUD","Счётчик FPS на экране"},{"BoostFPS","Оптимизация FPS (Буст)"},{"RemoveFog","Убрать туман"},{"NoSmoke","Нет дыма"},{"NoRadiation","Убрать эффект радиации"},{"PurpleRadiation","Фиолетовая радиация"},{"PurpleAtmosphere","Фиолетовая атмосфера"},{"PurpleCrosshair","Фиолетовый прицел"},{"PurpleVignette","Фиолетовая рамка экрана"},{"HitKillSounds","Звуки попаданий и убийств"},{"PurpleKillEffect","Фиолетовый эффект убийства"},{"BlackSky","Чёрное небо"},{"SmallCrosshair","Маленький прицел / нет разброса"},{"NoRecoil","Нет отдачи"}})do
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
                { Key = "Cat_Aye641Aim", Text = 999008, Stack = StackAim },
                { Key = "Cat_Danger", Text = 999010, Stack = StackDanger }
            }
        }
        
    end
    if SettingPageDefine.ModMenu then
        local hasModMenu = false
        for i = 1, #SettingCatalog do
            if type(SettingCatalog[i]) == "table" and SettingCatalog[i].Key == "ModMenu" then
                hasModMenu = true
                break
            end
        end
        if not hasModMenu then
            table.insert(SettingCatalog, SettingPageDefine.ModMenu)
        end
    end

    if type(__Aye641BindPage) == "function" and SettingPageDefine.ModMenu then
        pcall(__Aye641BindPage, SettingPageDefine.ModMenu, AliasMap)
    end

    local UIManager = _G.UIManager or (package and package.loaded and package.loaded["GameLua.Mod.BaseMod.Common.UI.UIManager"])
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
    if type(__Aye641Diag) == "function" then
        __Aye641Diag(_G.ModMenuInitialized and "menu_ok" or "menu_no_uimgr", "UIManager=" .. tostring(UIManager ~= nil))
    end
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
    if type(_G.__AYE641_LAKICH_WATCH_PASS) == "function" and (not _G.__LastLakichWatchAt or bpWatchNow - _G.__LastLakichWatchAt >= 2.5) then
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
    -- CHẶN HIGGSBOSON THEO THỜI GIAN THỰC LÀM AN TOÀN TUYỆT ĐỐI MÀ KHÔNG GÂY VĂNG GAME
    if not _G.__Aye641NextHiggsAt or bpWatchNow >= _G.__Aye641NextHiggsAt or (_G.__Aye641NextHiggsAt - bpWatchNow) > 2.0 then
        _G.__Aye641NextHiggsAt = bpWatchNow + 1.0
        pcall(function()
            if Valid(pc) then
                local hb = pc.HiggsBoson
                if hb then hb.bMHActive = false; hb.bCallPreReplication = false end
                local hbc = pc.HiggsBosonComponent
                if hbc then hbc.bMHActive = false; hbc.bCallPreReplication = false end
            end
        end)
    end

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
-- Optional emote-unlock code removed.
-- ============================================================
-- ============================================================
-- AUTO FEEDBACK SYSTEM (Telegram) - ALL RANKS SUPPORTED
-- ============================================================
-- Автоматическое создание и отправка скриншотов удалены.
-- ============================================================
-- ⚡ MISSING BYPASSES PACK — AUTO-RUN ON FILE LOAD
-- ============================================================================
function _G.InstallMissingBypasses()
    _G.__MISSING_BYPASSES_LOADED = true
    if _G.SetupProcessEventHook then pcall(_G.SetupProcessEventHook) end
    if _G.__AYE641_REFRESH_AKMOD then pcall(_G.__AYE641_REFRESH_AKMOD) end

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
    _G.Aye641EnableAggressiveBypasses = true
        if true then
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
        if not _G.__AYE641_JIT_ATTACHED and jit and jit.attach then
            _G.__AYE641_JIT_ATTACHED = true
            jit.attach(function() end, "bc")
        end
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

        local hia = safeRequire("GameLua.Mod.BaseMod.Client.Security.ClientGlueHiaSystem")
    if hia then hia.CheckHitIntegrity = nop; hia.InitSession = nop; hia.OnBattleEnd = nop end
    local pcNotify = safeRequire("GameLua.Mod.BaseMod.Common.Security.SecurityNotifyPCFeature")
    if pcNotify then
        pcNotify.ClientRPC_SyncBanID = nop; pcNotify.ClientRPC_StrongTips = nop
        pcNotify.ClientRPC_NormalTips = nop; pcNotify.Notify = nop
        pcNotify.ClientRPC_NotifyBan = nop; pcNotify.ClientRPC_NotifyPunish = nop
        pcNotify.ClientRPC_NotifyIllegalProgram = nop
    end
    local rpu = safeRequire("GameLua.Mod.BaseMod.Common.Security.ReportPlayerUtils")
    if rpu then rpu.ReportPlayer = nop; rpu.SubmitReport = nop; rpu.SendReport = nop; rpu.ReportAbnormal = nop end
    local cfs = safeRequire("GameLua.Mod.BaseMod.Client.Security.ClientCircleFlowSubsystem")
    if cfs then cfs.ReportCircleFlow = nop; cfs.SendCircleFlow = nop; cfs.CheckCircleFlow = nop end
    local psis = safeRequire("GameLua.Mod.BaseMod.Common.Security.PlayerSecurityInfoSubsystem")
    if psis then psis.ReportCheat = nop; psis.ReportSuspicious = nop; psis.SendSecurityData = nop; psis.CollectSecurityInfo = nop end
    local mes = safeRequire("GameLua.Mod.BaseMod.Common.Security.ModifierExceptionSubsystem")
    if mes then mes.ReportModifier = nop; mes.OnModifierException = nop; mes.SendException = nop; mes.CheckModifier = nop end
    local qrm = safeRequire("GameLua.Mod.BaseMod.Client.Security.ClientQuickReportMaliciousTeammate")
    if qrm then qrm.ReportTeammate = nop; qrm.SubmitQuickReport = nop; qrm.SendQuickReport = nop end
    local beh = safeRequire("GameLua.Mod.Escape.Gameplay.Subsystem.BehaviorScoreSubsystem")
    if beh then beh.OnHandleBehaviorScore = nop; beh.AIPerceptionScore = nop; beh.ReportBehavior = nop; beh.CalcFinalScore = retZero end
    local wr = safeRequire("client.network.Protocol.WeekRportHandler")
    if wr then wr.SendWeekReport = nop; wr.ReportWeekData = nop; wr.OnWeekReport = nop end
    pcall(function()
        local sm = safeRequire("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if sm and type(sm.Get) == "function" then
            for _, sn in ipairs({"SpeedCheckSubsystem","WallCheckSubsystem","MD5CheckSubsystem","PakVerifySubsystem","SignatureVerifySubsystem","HeartbeatSubsystem","PlayerKillFlowSubsystem","DataLayerSubsystem","SimulateCharacterSubsystem"}) do
                local ok, sub = pcall(sm.Get, sm, sn)
                if ok and type(sub) == "table" then
                    sub.StartCheck = nop; sub.ReportAbnormal = nop; sub.SendReport = nop
                    sub.IsNormal = retTrue; sub.Verify = retTrue
                end
            end
        end
    end)
    pcall(function()
        if type(_G.ExceptionHandler) == "table" then
            _G.ExceptionHandler.ReportException = nop; _G.ExceptionHandler.HandleException = nop; _G.ExceptionHandler.PostException = nop
        end
        if type(_G.PlayerSecurityInfo) == "table" then
            _G.PlayerSecurityInfo.ReportCheat = nop; _G.PlayerSecurityInfo.ReportSuspicious = nop
            _G.PlayerSecurityInfo.SendSecurityData = nop; _G.PlayerSecurityInfo.CollectSecurityInfo = nop
        end
        if type(_G.ServerDataMgr) == "table" and type(_G.ServerDataMgr.DeletablePlayerResultKey) == "table" then
            _G.ServerDataMgr.DeletablePlayerResultKey.SuspiciousHitCount = true
            _G.ServerDataMgr.DeletablePlayerResultKey.EspTotalSimTraceCnt = true
            _G.ServerDataMgr.DeletablePlayerResultKey.EspTotalImeFocusCnt = true
            _G.ServerDataMgr.DeletablePlayerResultKey.ClientGravityAnomalyCount = true
        end
    end)
    -- 15. PACKAGE.LOADED SWEEPER
    pcall(function()
        if type(package) == "table" and type(package.loaded) == "table" and _G.__AYE641_PATCHED_REQ_MODS then
            for modName, modTbl in pairs(package.loaded) do
                if type(modName) == "string" and type(modTbl) == "table" and not _G.__AYE641_PATCHED_REQ_MODS[modTbl] then
                    local ln = modName:lower()
                    if ln:find("security", 1, true) or ln:find("report", 1, true) or ln:find("tss", 1, true) or ln:find("coronalab", 1, true) or ln:find("hawkeye", 1, true) then
                        _G.__AYE641_PATCHED_REQ_MODS[modTbl] = true
                        for k, v in pairs(modTbl) do
                            if type(v) == "function" and type(k) == "string" and (k:find("Report") or k:find("Send") or k:find("Verify") or k:find("Check")) then
                                pcall(function() modTbl[k] = nop end)
                            end
                        end
                    end
                end
            end
        end
    end)

    if not _G.__MISSING_BYPASSES_BANNER then
        _G.__MISSING_BYPASSES_BANNER = true
        print("[@aye641] v20 Extended Bypass Suite auto-installed on file load")
    end
end

-- ⚡ AUTO-RUN: File load hote hi turant chalega
pcall(_G.InstallMissingBypasses)
if _G.__Aye641PatchTss then pcall(_G.__Aye641PatchTss) end
pcall(function()
    local okT, tk = pcall(require, "common.time_ticker")
    if okT and tk and type(tk.AddTimerLoop) == "function" then
        if _G.__AYE641_MISSING_LOOP and type(tk.RemoveTimer) == "function" then
            pcall(tk.RemoveTimer, _G.__AYE641_MISSING_LOOP)
        end
        local gen = (_G.__AYE641_MISSING_LOOP_GEN or 0) + 1
        _G.__AYE641_MISSING_LOOP_GEN = gen
        _G.__AYE641_MISSING_LOOP = tk.AddTimerLoop(4.0, function()
            if _G.__AYE641_MISSING_LOOP_GEN ~= gen then return end
            if _G.__AYE641_ENSURE_ALL_HOOKS then pcall(_G.__AYE641_ENSURE_ALL_HOOKS, false) end
        end)
    end
end)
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
    Name=false, Line=false, Box=false, Health=false, Distance=false, Skeleton=false, GroinHighlight=false, Counter=false, GrenadeWarning=false, LootBox=false, ESPv2=false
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
-- Upgrade ESP intervals to 60Hz with optimized scan/transform/build budget.
if (_G.g_vipserver_VIPShotESP.PerformanceRevision or 0) < 3 then
    _G.g_vipserver_VIPShotESP.UpdateInterval = 1.0 / 60.0
    _G.g_vipserver_VIPShotESP.ScanInterval = 0.25
    _G.g_vipserver_VIPShotESP.TransformInterval = 0.60
    _G.g_vipserver_VIPShotESP.WidgetBuildBudget = 48
    _G.g_vipserver_VIPShotESP.PerformanceRevision = 3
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
    Groins = {},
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
local ESP_REAL = g_vipserver_ESPColor(0.74, 0.22, 1.00, 0.98)
local ESP_BOT  = g_vipserver_ESPColor(0.58, 0.36, 1.00, 0.96)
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
    Text=g_vipserver_ESPColor(0.97,0.92,1.00,1.0),
    Background=g_vipserver_ESPColor(0.11,0.03,0.20,0.92),
    Empty=g_vipserver_ESPColor(0.16,0.05,0.28,0.90)}
local ESP_BOT_THEME = {Key="BOT",Main=ESP_BOT,Light=ESP_BOT_LIGHT,
    Text=g_vipserver_ESPColor(0.94,0.92,1.00,1.0),
    Background=g_vipserver_ESPColor(0.08,0.05,0.20,0.90),
    Empty=g_vipserver_ESPColor(0.12,0.09,0.26,0.88)}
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
    if false then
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
    for _, group in pairs(g_vipserver_ShotESP.Groins or {}) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    for _, group in pairs(g_vipserver_ShotESP.Headers) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    for _, group in pairs(g_vipserver_ShotESP.Footers) do for _,data in ipairs(group) do g_vipserver_ESPDestroyWidgetData(data) end end
    g_vipserver_ShotESP.Lines = {}
    g_vipserver_ShotESP.Names = {}
    g_vipserver_ShotESP.Boxes = {}
    g_vipserver_ShotESP.HealthBars = {}
    g_vipserver_ShotESP.Skeletons = {}
    g_vipserver_ShotESP.Groins = {}
    for _, data in pairs(g_vipserver_ShotESP.HeaderRoots) do g_vipserver_ESPDestroyWidgetData(data) end
    g_vipserver_ShotESP.HeaderRoots = {}
    g_vipserver_ShotESP.Headers = {}
    g_vipserver_ShotESP.Footers = {}
    g_vipserver_ShotESP.BuildStage = {}
    g_vipserver_ShotESP.BoneNameCache = {}
    for _,data in pairs(g_vipserver_ShotESP.Decorations) do g_vipserver_ESPDestroyWidgetData(data) end
    if g_vipserver_ShotESP.AimWarningBanner then
        g_vipserver_ESPDestroyWidgetData({ Widget = g_vipserver_ShotESP.AimWarningBanner })
        g_vipserver_ShotESP.AimWarningBanner = nil
        g_vipserver_ShotESP.AimWarningSlot = nil
        g_vipserver_ShotESP.AimWarningVisible = false
    end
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
    local py = y1 - thickness * 0.5
    local posChanged = (not data.LastPosX) or math.abs(data.LastPosX - x1) >= 0.50 or math.abs(data.LastPosY - py) >= 0.50
    if posChanged then
        local posVec = data.PosVec
        if not posVec then
            posVec = g_vipserver_ESPV2(x1, py)
            data.PosVec = posVec
        else
            posVec.X = x1; posVec.Y = py
        end
        data.Slot:SetPosition(posVec)
        data.LastPosX, data.LastPosY = x1, py
    end
    local sizeChanged = (not data.LastLen) or math.abs(data.LastLen - len) >= 0.75 or math.abs((data.LastThick or 0) - thickness) >= 0.05
    if sizeChanged then
        local sizeVec = data.SizeVec
        if not sizeVec then
            sizeVec = g_vipserver_ESPV2(len, thickness)
            data.SizeVec = sizeVec
        else
            sizeVec.X = len; sizeVec.Y = thickness
        end
        data.Slot:SetSize(sizeVec)
        data.LastLen, data.LastThick = len, thickness
    end
    if (not data.LastAngle) or math.abs(data.LastAngle - angle) >= 0.15 then
        data.Widget:SetRenderAngle(angle)
        data.LastAngle = angle
    end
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
        math.abs(data.X1 - x1) < 0.65 and math.abs(data.Y1 - y1) < 0.65 and
        math.abs(data.X2 - x2) < 0.65 and math.abs(data.Y2 - y2) < 0.65 and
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
        if ok then
            pooled.Visible=true
            if pooled.Groups and pooled.Groups.Health then pooled.Groups.Health.Filled = nil end
            pooled.LastHealthDirty = true
            return pooled
        end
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
    local moved=not data.X or math.abs(data.X-x)>=.50 or math.abs(data.Y-y)>=.50
    local scaled=not data.Scale or math.abs(data.Scale-scale)>=.002
    if moved then
        local pv=data.DecoPosVec
        if not pv then pv=g_vipserver_ESPV2(x,y); data.DecoPosVec=pv else pv.X=x; pv.Y=y end
        local ok=pcall(data.Slot.SetPosition, data.Slot, pv)
        if ok then data.X,data.Y=x,y end
    end
    if scaled then
        local sv=data.DecoScaleVec
        if not sv then sv=g_vipserver_ESPV2(scale,scale); data.DecoScaleVec=sv else sv.X=scale; sv.Y=scale end
        local ok=pcall(data.Widget.SetRenderScale, data.Widget, sv)
        if ok then data.Scale=scale else data.Scale=nil end
    end
    if data.Visible~=true then
        local ok=pcall(_aye_set_vis, data.Widget, UEnums.ESlateVisibility.HitTestInvisible)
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
        local prev=health.Filled
        if prev~=filled or healthTypeChanged or (data.LastHealthDirty == true) then
            local okAll=true
            if healthTypeChanged or type(prev)~="number" or prev<0 then
                for i=1,8 do
                    local w=health[i+1] and health[i+1].Widget
                    if w then
                        local ok=pcall(w.SetBrushColor, w, i<=filled and theme.Main or theme.Empty)
                        if w.InvalidateLayoutAndVolatility then pcall(w.InvalidateLayoutAndVolatility, w) end
                        if not ok then okAll=false end
                    end
                end
            else
                local lo,hi=math.min(prev,filled)+1,math.max(prev,filled)
                for i=lo,hi do
                    if i>=1 and i<=8 then
                        local w=health[i+1] and health[i+1].Widget
                        if w then
                            local ok=pcall(w.SetBrushColor, w, i<=filled and theme.Main or theme.Empty)
                            if w.InvalidateLayoutAndVolatility then pcall(w.InvalidateLayoutAndVolatility, w) end
                            if not ok then okAll=false end
                        end
                    end
                end
            end
            if okAll then health.Filled=filled; data.LastHealthDirty=false end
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


g_vipserver_ShotESP._GroinBones = {"pelvis","Pelvis","spine_01","Hips"}
g_vipserver_ShotESP._UpdateGroin = function(key, character, pc, headScreen, footScreen, enabled, isKnocked)
    local groins = g_vipserver_ShotESP.Groins
    if not groins then groins = {}; g_vipserver_ShotESP.Groins = groins end
    local group = groins[key]
    if not enabled then g_vipserver_ESPHideGroup(group) return end
    local center = nil
    local mesh = g_vipserver_ShotESP.BoneMeshes[key]
    if not g_vipserver_ESPValid(mesh) then
        pcall(function() mesh = character.Mesh or (character.GetMesh and character:GetMesh()) end)
    end
    if g_vipserver_ESPValid(mesh) then
        local cache = g_vipserver_ShotESP.BoneNameCache[key]
        if not cache then cache = {}; g_vipserver_ShotESP.BoneNameCache[key] = cache end
        center = g_vipserver_ESPBoneScreen(pc, mesh, "groin_pelvis", g_vipserver_ShotESP._GroinBones, cache)
    end
    if not center and headScreen and footScreen then
        center = { X = (headScreen.X + footScreen.X) * 0.5, Y = headScreen.Y + (footScreen.Y - headScreen.Y) * 0.52 }
    end
    if not center then g_vipserver_ESPHideGroup(group) return end
    local bodyH = (headScreen and footScreen) and math.abs(footScreen.Y - headScreen.Y) or 120.0
    local r = math.max(5.0, math.min(20.0, bodyH * 0.085))
    local thick = math.max(1.4, math.min(3.0, bodyH * 0.015))
    local col = isKnocked and (g_vipserver_ShotESP._KnockedLineCol or g_vipserver_ESPColor(1.0, 0.12, 0.12, 0.98))
        or (g_vipserver_ShotESP._GroinPurpleCol or g_vipserver_ESPColor(0.84, 0.24, 1.00, 0.98))
    if not isKnocked and not g_vipserver_ShotESP._GroinPurpleCol then g_vipserver_ShotESP._GroinPurpleCol = col end
    group = g_vipserver_ESPLineGroup(groins, key, 6, col)
    if not group then return end
    local colorKey = isKnocked and "KNOCKED" or "GROIN_PURPLE"
    if group.ColorKey ~= colorKey then
        for i = 1, 6 do
            if group[i] and g_vipserver_ESPValid(group[i].Widget) then
                pcall(group[i].Widget.SetBrushColor, group[i].Widget, col)
            end
        end
        group.ColorKey = colorKey
    end
    local cx, cy = center.X, center.Y + r * 0.15
    g_vipserver_ESPDrawLine(group[1], cx, cy - r, cx + r, cy, thick)
    g_vipserver_ESPDrawLine(group[2], cx + r, cy, cx, cy + r, thick)
    g_vipserver_ESPDrawLine(group[3], cx, cy + r, cx - r, cy, thick)
    g_vipserver_ESPDrawLine(group[4], cx - r, cy, cx, cy - r, thick)
    g_vipserver_ESPDrawLine(group[5], cx - r * 0.45, cy, cx + r * 0.45, cy, thick)
    g_vipserver_ESPDrawLine(group[6], cx, cy - r * 0.45, cx, cy + r * 0.45, thick)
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
    local distCache = g_vipserver_ShotESP._DistLabelCache
    if not distCache then distCache = {}; g_vipserver_ShotESP._DistLabelCache = distCache end
    local distanceLabel = distCache[dist]
    if not distanceLabel then
        distanceLabel = tostring(dist) .. " м"
        if dist <= 600 then distCache[dist] = distanceLabel end
    end

    local bodyH=(footScreen and math.abs(footScreen.Y-headScreen.Y)) or 120.0
    local charCount = data.CachedCharCount
    if data.CachedCharName ~= name then
        charCount = #name
        if utf8 and utf8.len then
            local okLen, ulen = pcall(utf8.len, name)
            if okLen and ulen then charCount = ulen end
        end
        data.CachedCharName = name
        data.CachedCharCount = charCount
    end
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
    local layoutChanged=not data.LayoutX or math.abs(data.LayoutX-x)>=0.5 or math.abs(data.LayoutY-y)>=0.5 or
        math.abs((data.LayoutW or 0)-w)>=1.0 or math.abs((data.LayoutH or 0)-hh)>=1.0

    local applied = true
    local distChanged = not data.DistX or math.abs(data.DistX-distX)>=0.5 or math.abs((data.DistY or 0)-distY)>=0.5
    do
        local shownName = showName and name or ""
        local shownDistance = showDistance and distanceLabel or ""
        if data.LastName ~= shownName then
            data.Text:SetText(shownName)
            data.LastName = shownName
        end
        if not data.NameScale or math.abs(data.NameScale-nameScale)>=0.03 then
            local nv=data.NameScaleVec; if not nv then nv=g_vipserver_ESPV2(nameScale,nameScale); data.NameScaleVec=nv else nv.X=nameScale; nv.Y=nameScale end
            data.Text:SetRenderScale(nv)
            data.NameScale=nameScale
        end
        if not data.DistanceScale or math.abs(data.DistanceScale-distanceScale)>=0.03 then
            local dv=data.DistScaleVec; if not dv then dv=g_vipserver_ESPV2(distanceScale,distanceScale); data.DistScaleVec=dv else dv.X=distanceScale; dv.Y=distanceScale end
            data.DistanceText:SetRenderScale(dv)
            data.DistanceScale=distanceScale
        end
        local distTextChanged = (data.LastDistance ~= shownDistance)
        if distTextChanged then
            data.DistanceText:SetText(shownDistance)
            data.LastDistance = shownDistance
            if data.DistanceText.InvalidateLayoutAndVolatility then
                pcall(data.DistanceText.InvalidateLayoutAndVolatility, data.DistanceText)
            end
        end
        if nameVisibilityChanged then
            data.Text:SetWidgetVisibility(showName and UEnums.ESlateVisibility.HitTestInvisible or UEnums.ESlateVisibility.Collapsed)
        end
        if distanceVisibilityChanged then
            data.DistanceText:SetWidgetVisibility(showDistance and UEnums.ESlateVisibility.HitTestInvisible or UEnums.ESlateVisibility.Collapsed)
        end

        -- Move the container to match the header octagon exactly
        if layoutChanged then
            local sp=data.SlotPosVec; if not sp then sp=g_vipserver_ESPV2(x,y); data.SlotPosVec=sp else sp.X=x; sp.Y=y end
            local ss=data.SlotSizeVec; if not ss then ss=g_vipserver_ESPV2(w,hh); data.SlotSizeVec=ss else ss.X=w; ss.Y=hh end
            data.Slot:SetPosition(sp)
            data.Slot:SetSize(ss)
            data.LayoutX,data.LayoutY,data.LayoutW,data.LayoutH=x,y,w,hh
        end

        -- Name text centered inside container (matches header box center)
        if not data.TextW or math.abs(data.TextW-w)>=1.0 or math.abs((data.TextH or 0)-hh)>=1.0 then
            local tp=data.TextPosVec; if not tp then tp=g_vipserver_ESPV2(w*0.5,hh*0.5); data.TextPosVec=tp else tp.X=w*0.5; tp.Y=hh*0.5 end
            data.TextSlot:SetPosition(tp)
            data.TextW, data.TextH = w, hh
        end

        -- Distance text below the feet (always update DistPosVec before SetPosition)
        if distChanged or distTextChanged or layoutChanged then
            local dp=data.DistPosVec; if not dp then dp=g_vipserver_ESPV2(distX,distY); data.DistPosVec=dp else dp.X=distX; dp.Y=distY end
            data.DistanceSlot:SetPosition(dp)
            data.DistX, data.DistY = distX, distY
        end

        if data.ContainerVisible~=true then
            data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
        end
    end
    if not applied then return end
    data.ShowName,data.ShowDistance=showName,showDistance
    data.NameScale=nameScale
    data.DistanceScale=distanceScale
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
        g_vipserver_ShotESP.Skeletons,g_vipserver_ShotESP.Groins or {},g_vipserver_ShotESP.Headers,g_vipserver_ShotESP.Footers}) do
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
    local red = g_vipserver_ESPColor(0.76, 0.22, 1.00, 0.95)
    local orange = g_vipserver_ESPColor(0.55, 0.14, 0.92, 0.70)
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
            g_vipserver_ESPSetTextColor(GrenadeESP.Banner, g_vipserver_ESPColor(0.84, 0.34, 1.0, 1.0))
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
                        and g_vipserver_ESPColor(0.88, 0.26, 1.0, 1.0)
                        or g_vipserver_ESPColor(0.72, 0.44, 1.0, 1.0)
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
local function LootBoxResetWorldState()
    LootBoxESP.CachedBoxes = {}
    LootBoxESP.NextScanAt = -999.0
    LootBoxResetWidgets()
end
g_vipserver_ShotESP.ResetLootBox = LootBoxResetWidgets

local function LootBoxEnsureItem(idx, canvas)
    local item = LootBoxESP.Items[idx]
    if item and item.Lines and #item.Lines == 4 and g_vipserver_ESPValid(item.Text) then
        return item
    end
    item = item or {}
    item.Lines = item.Lines or {}
    local col = g_vipserver_ESPColor(0.76, 0.32, 1.0, 0.95)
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
            g_vipserver_ESPSetTextColor(txt, g_vipserver_ESPColor(0.88, 0.56, 1.0, 1.0))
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
        for _, clsName in ipairs({"PlayerTombBox", "/Script/ShadowTrackerExtra.PlayerTombBox", "STExtraTombBox", "PlayerDeadInventoryBox"}) do
            local ok, cls = pcall(import, clsName)
            if ok and cls and not seenCls[cls] then
                seenCls[cls] = true
                local arr = nil
                pcall(function() arr = slua.Array(UEnums.EPropertyClass.Object, cls) end)
                if not arr then
                    pcall(function() arr = slua.Array(cls) end)
                end
                LootBoxESP.Classes[#LootBoxESP.Classes + 1] = { Class = cls, Array = arr }
            end
        end
    end
    local world = g_vipserver_ESPWorld()
    local gs = LootBoxESP.GS
    if not gs then
        local okGS, mod = pcall(import, "GameplayStatics")
        if okGS and mod then gs = mod; LootBoxESP.GS = mod end
    end
    local canGameFast = Game and type(Game.GetActorsByClass) == "function"
    local canGS = gs and type(gs.GetAllActorsOfClass) == "function" and world
    if not canGameFast and not canGS then return end

    local found, seen = {}, {}
    for _, entry in ipairs(LootBoxESP.Classes) do
        local actors = nil
        if canGameFast then
            local okG, resG = pcall(Game.GetActorsByClass, Game, entry.Class)
            if okG and resG then actors = resG end
        end
        if not actors and canGS and entry.Array then
            local ok, res = pcall(gs.GetAllActorsOfClass, world, entry.Class, entry.Array)
            if ok and res then
                actors = res
            elseif ok then
                actors = entry.Array
            else
                ok, res = pcall(gs.GetAllActorsOfClass, gs, world, entry.Class, entry.Array)
                if ok then actors = res or entry.Array end
            end
        end
        if actors then
            local count = 0
            pcall(function()
                count = type(actors.Num) == "function" and actors:Num() or #actors
            end)
            count = math.min(tonumber(count) or 0, 128)
            for i = 1, count do
                local a = nil
                pcall(function() a = (type(actors.Get) == "function" and actors:Get(i - 1)) or actors[i] end)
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
            for _, kw in ipairs({"monster", "zombie", "dog", "hound", "wolf", "boss", "pve", "scavenger", "mutant", "creature", "npc", "ai_", "bot_", "infected", "pet", "companion", "guard", "soldier", "swarm", "spider", "mecha", "drone"}) do
                if combined:find(kw, 1, true) then isReal = false; return end
            end
            if box.bIsAI == true or box.IsAI == true or box.bIsABot == true or box.bIsBotBox == true or box.IsAIBox == true then isReal = false; return end
            if type(box.IsBot) == "function" then
                local okB, bVal = pcall(box.IsBot, box)
                if okB and bVal == true then isReal = false; return end
            elseif box.IsBot == true then
                isReal = false; return
            end
            local ps = box.PlayerState or box.OwnerPlayerState
            if ps and (ps.bIsABot == true or ps.bIsBot == true or ps.bIsAI == true) then isReal = false; return end
            local owner = box.OwnerPawn or box.OwnerCharacter or box.Owner
            if owner and g_vipserver_ESPValid(owner) then
                if g_vipserver_ESPIsBot(owner, g_vipserver_ESPGetPlayerKey(owner)) then
                    isReal = false; return
                end
            end
            local pk = box.PlayerKey or box.OwnerPlayerKey
            if pk ~= nil and ESPShared.PlayerIsBotCache and ESPShared.PlayerIsBotCache[tostring(pk)] == true then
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
    local buildBudget = tonumber(_G.g_vipserver_VIPShotESP.WidgetBuildBudget) or 24
    if buildBudget ~= buildBudget or buildBudget == math.huge then buildBudget = 96 end
    g_vipserver_ShotESP.BuildRemaining = math.max(1, math.floor(buildBudget))
    _G.g_vipserver_VIPShotESP.MaxRendered = 14

    local world = g_vipserver_ESPWorld()
    ESPShared.Events.WorldChanged(world)
    if world ~= g_vipserver_ShotESP.LastWorld then
        g_vipserver_ESPResetWidgets()
        GrenadeResetWorldState()
        LootBoxResetWorldState()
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
    local scanIv = tonumber(_G.g_vipserver_VIPShotESP.ScanInterval) or 0.35
    if (now - g_vipserver_ShotESP.LastScanClock) >= scanIv then
        pc, realCount, botCount = g_vipserver_ESPScanEnemies()
        g_vipserver_ShotESP.LastScanClock = now
        g_vipserver_ShotESP.RealCount, g_vipserver_ShotESP.BotCount = realCount, botCount
    end
    pc = pc or g_vipserver_ESPGetController()
    if not pc then return end

    local txIv = tonumber(_G.g_vipserver_VIPShotESP.TransformInterval) or 0.50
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
        local rc, bc = g_vipserver_ShotESP.RealCount or 0, g_vipserver_ShotESP.BotCount or 0
        if not isFiringNow and (g_vipserver_ShotESP._LastCntR ~= rc or g_vipserver_ShotESP._LastCntB ~= bc or math.abs((g_vipserver_ShotESP._LastCntX or -1) - originCenter.X) >= 2.0) then
            g_vipserver_ShotESP._LastCntR, g_vipserver_ShotESP._LastCntB, g_vipserver_ShotESP._LastCntX = rc, bc, originCenter.X
            ChetanCounter.Update(rc, bc, canvas, originCenter.X, 36.0)
        end
    else
        g_vipserver_ShotESP._LastCntR = nil
        ChetanCounter.Hide()
    end

    pcall(GrenadeUpdate, pc, me, myLoc, canvas, originCenter.X, now, opt.HideBots == true, isFiringNow)
    if not isFiringNow and (now - (g_vipserver_ShotESP.LastLootClock or 0)) >= 0.15 then
        g_vipserver_ShotESP.LastLootClock = now
        pcall(LootBoxUpdate, pc, me, myLoc, canvas, now)
    end

    do
        local aimingAtMe = false
        local myWarnPos = (_G.Aye641GetBonePos and _G.Aye641GetBonePos(me, "head", 1))
            or (myLoc and { X = myLoc.X, Y = myLoc.Y, Z = myLoc.Z + 55.0 })
        if myWarnPos and _G.Aye641EnemyAimMetrics and g_vipserver_ShotESP.Enemies then
            for _, item in ipairs(g_vipserver_ShotESP.Enemies) do
                local c = item and item.Character
                if c and (tonumber(item.Distance) or 999) <= 350.0 then
                    local rec = ESPShared.GetFrameRecord(c)
                    if rec and rec.Alive and not ESPShared.Events.IsKnocked(c, rec) then
                        local toward, _, angDeg = _G.Aye641EnemyAimMetrics(c, myWarnPos)
                        if toward and angDeg <= 5.0 then
                            aimingAtMe = true
                            break
                        end
                    end
                end
            end
        end
        local banner = g_vipserver_ShotESP.AimWarningBanner
        if aimingAtMe then
            if not g_vipserver_ESPValid(banner) and g_vipserver_ESPValid(canvas) then
                pcall(function()
                    local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock", canvas)
                    if not g_vipserver_ESPValid(txt) then return end
                    local slot = canvas:AddChildToCanvas(txt)
                    if not slot then txt:RemoveFromParent(); return end
                    slot:SetAutoSize(true)
                    slot:SetAlignment(g_vipserver_ESPV2(0.5, 0.5))
                    slot:SetZOrder(96)
                    g_vipserver_ESPSetFont(txt, 18)
                    g_vipserver_ESPSetTextColor(txt, g_vipserver_ESPColor(1.0, 0.16, 0.16, 1.0))
                    pcall(txt.SetText, txt, "ENEMY IS AIMING AT YOU")
                    pcall(_aye_set_vis, txt, UEnums.ESlateVisibility.Collapsed)
                    g_vipserver_ShotESP.AimWarningBanner = txt
                    g_vipserver_ShotESP.AimWarningSlot = slot
                    g_vipserver_ShotESP.AimWarningVisible = false
                    banner = txt
                end)
            end
            if g_vipserver_ESPValid(banner) then
                if g_vipserver_ShotESP.AimWarningSlot then
                    pcall(g_vipserver_ShotESP.AimWarningSlot.SetPosition, g_vipserver_ShotESP.AimWarningSlot, g_vipserver_ESPV2(originCenter.X, 150.0))
                end
                if not g_vipserver_ShotESP.AimWarningVisible then
                    pcall(_aye_set_vis, banner, UEnums.ESlateVisibility.HitTestInvisible)
                    if banner.InvalidateLayoutAndVolatility then pcall(banner.InvalidateLayoutAndVolatility, banner) end
                    g_vipserver_ShotESP.AimWarningVisible = true
                end
            end
        elseif g_vipserver_ShotESP.AimWarningVisible and g_vipserver_ESPValid(banner) then
            pcall(_aye_set_vis, banner, UEnums.ESlateVisibility.Collapsed)
            g_vipserver_ShotESP.AimWarningVisible = false
        end
    end

    local detailedEnabled=opt.Name or opt.Line or opt.Box or opt.Health or opt.Distance or opt.Skeleton or opt.GroinHighlight
    if not detailedEnabled then
        for key in pairs(active) do active[key]=nil end
        g_vipserver_ESPPrune(active,alive)
        return
    end

    for key in pairs(active) do active[key]=nil end
    local configuredMax=math.floor(ESPShared.SafeNumber(_G.g_vipserver_VIPShotESP.MaxRendered,14,1,64))
    if isFiringNow and #g_vipserver_ShotESP.Enemies > 1 and (now - (g_vipserver_ShotESP.LastSortClock or 0)) >= 0.12 then
        g_vipserver_ShotESP.LastSortClock = now
        table.sort(g_vipserver_ShotESP.Enemies, function(a, b)
            return (a.Distance or 999999) < (b.Distance or 999999)
        end)
    end
    local maxRendered = isFiringNow and math.min(configuredMax, 3) or configuredMax
    local renderedCount=0
    local ESP_KNOCKED_LINE = g_vipserver_ShotESP._KnockedLineCol
    if not ESP_KNOCKED_LINE then ESP_KNOCKED_LINE = g_vipserver_ESPColor(1.0, 0.12, 0.12, 0.98); g_vipserver_ShotESP._KnockedLineCol = ESP_KNOCKED_LINE end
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
                    pcall(line.Widget.SetBrushColor, line.Widget, color)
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
                if g_vipserver_ShotESP._UpdateGroin then g_vipserver_ShotESP._UpdateGroin(key, c, pc, headScreen, footScreen, opt.GroinHighlight == true, isKnocked) end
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
        local interval=1/60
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
                local magicScaleValue=content:match("%f[%w_]MagicScale%s*=%s*([%d%.%-]+)")
                if magicScaleValue then S.MagicScale=number(magicScaleValue,50,200,S.MagicScale) end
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
local v2Valid={Name=true,Line=true,Box=true,Health=true,Distance=true,Skeleton=true,GroinHighlight=true,Counter=true,HideBots=true,LootBox=true,GrenadeWarning=true}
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
        "  MagicScale = "..tostring(S.MagicScale)..",",
        "  MagicFOVVisible = "..tostring(S.MagicFOVVisible)..","}
    for _,key in ipairs(v2Keys) do
        rows[#rows+1]="  "..key.." = "..tostring(_G.g_vipserver_ESPOptions[key]==true).."," 
    end
    rows[#rows+1]="  HideBots = "..tostring(_G.g_vipserver_ESPOptions.HideBots==true)..","
    rows[#rows+1]="  LootBox = "..tostring(_G.g_vipserver_ESPOptions.LootBox==true)..","
    rows[#rows+1]="  GrenadeWarning = "..tostring(_G.g_vipserver_ESPOptions.GrenadeWarning==true)..","
    rows[#rows+1]="  GroinHighlight = "..tostring(_G.g_vipserver_ESPOptions.GroinHighlight==true)..","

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
    if immediate then
        if F.Save() then F.Dirty=false end
        if type(_G.SaveModSettings)=="function" then pcall(_G.SaveModSettings) end
    end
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
    _G.Aye641IsADS = function(player, pc, camManager)
        local ads = false
        pcall(function()
            if player then
                if player.bIsGunADS == true or player.bIsGunADS == 1
                   or player.bIsWeaponAiming == true or player.bIsScope == true then
                    ads = true; return
                end
                if type(player.IsGunADS) == "function" and player:IsGunADS() then
                    ads = true; return
                end
                local wmc = player.WeaponManagerComponent
                if wmc then
                    if wmc.bIsGunADS == true or wmc.bIsWeaponAiming == true then ads = true; return end
                    local cw = wmc.CurrentWeaponReplicated
                    if cw and (cw.bIsGunADS == true or cw.bIsScope == true) then ads = true; return end
                end
            end
            local cm = camManager
            if not cm and pc then
                local okG, gs = pcall(import, "GameplayStatics")
                if okG and gs and gs.GetPlayerCameraManager then cm = gs.GetPlayerCameraManager(pc, 0) end
            end
            if cm and type(cm.GetFOVAngle) == "function" then
                local fovAng = tonumber(cm:GetFOVAngle())
                if fovAng and fovAng > 1.0 and fovAng < 72.0 then
                    ads = true; return
                end
            end
        end)
        return ads
    end
    function F.CircleDiameter(key)
        local v3 = _G.Aye641AimV3 and _G.Aye641AimV3.Settings
        local v3Active = v3 and (v3.AimEnabled or v3.AimShotgun or v3.AimSniperScope)
        if key ~= "magic" and v3Active then
            local fovVal = tonumber(v3.AimFOV)
            if finite(fovVal) and fovVal > 0 then
                local pc = F.PC and F.PC()
                local player = (type(g_vipserver_ESPGetLocalCharacter) == "function" and g_vipserver_ESPGetLocalCharacter())
                    or (pc and (pc.K2_GetPawn and pc:K2_GetPawn() or pc.Pawn))
                local isADS = _G.Aye641IsADS(player, pc)
                local scopeMult = (isADS and tonumber(v3.ScopeFOVMult)) or 1
                if not finite(scopeMult) or scopeMult < 1 then scopeMult = 1 end
                if scopeMult > 4 then scopeMult = 4 end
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
                local diam = ((fovVal * scopeMult) / 100.0) * (vpX / vpScale)
                return math.max(20, math.min((vpX / vpScale) * 4.5, diam))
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
                        C.Status="ready";C.Due=now+0.05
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
    -- Server-safe hitbox parameters: head > torso > compact limbs (stays within VerifyBulletHit tolerance)
    local zaletikTargets={
        head={Kind="SphereElems",Values={Radius=28.0}},
        neck_01={Kind="SphereElems",Values={Radius=16.0}},
        pelvis={Kind="BoxElems",Values={X=26.0,Y=30.0,Z=22.0}},
        spine_01={Kind="BoxElems",Values={X=22.0,Y=26.0,Z=20.0}},
        spine_02={Kind="BoxElems",Values={X=24.0,Y=28.0,Z=22.0}},
        spine_03={Kind="BoxElems",Values={X=26.0,Y=30.0,Z=24.0}},
        upperarm_l={Kind="SphylElems",Values={Radius=9.0,Length=22.0}},
        upperarm_r={Kind="SphylElems",Values={Radius=9.0,Length=22.0}},
        lowerarm_l={Kind="SphylElems",Values={Radius=8.0,Length=18.0}},
        lowerarm_r={Kind="SphylElems",Values={Radius=8.0,Length=18.0}},
        hand_l={Kind="SphereElems",Values={Radius=6.0}},
        hand_r={Kind="SphereElems",Values={Radius=6.0}},
        thigh_l={Kind="SphylElems",Values={Radius=10.0,Length=24.0}},
        thigh_r={Kind="SphylElems",Values={Radius=10.0,Length=24.0}},
        calf_l={Kind="SphylElems",Values={Radius=9.0,Length=20.0}},
        calf_r={Kind="SphylElems",Values={Radius=9.0,Length=20.0}},
        foot_l={Kind="SphylElems",Values={Radius=6.0,Length=14.0}},
        foot_r={Kind="SphylElems",Values={Radius=6.0,Length=14.0}}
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
        local rawScale=(tonumber(F.Settings.MagicScale) or 100)/100.0
        local mScale=math.max(0.5,math.min(1.5,0.5+rawScale*0.5))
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

    angles.Pitch = angles.Pitch + (math.random() - 0.5) * 0.035
    angles.Yaw   = angles.Yaw   + (math.random() - 0.5) * 0.035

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

    local isMk14 = wLower:find("mk14", 1, true) or wLower:find("мк14", 1, true)
        or wID == 1030007 or wID == 103007

    local isDMR = (not isBoltSniper) and (not isMk14) and (
        (wID >= 1030000 and wID < 1040000)
        or (wID >= 103000 and wID < 104000)
        or wLower:find("sks", 1, true) or wLower:find("slr", 1, true)
        or wLower:find("mini", 1, true)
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

local _visKSL, _visHR, _visVec, _visActorCls, _visGS, _visInited = nil, nil, nil, nil, nil, false
local function _visInit()
    if _visInited then return end
    _visInited = true
    _visKSL = UKismetSystemLibrary
    if not _visKSL then pcall(function() _visKSL = import("KismetSystemLibrary") end) end
    _visHR = HitResult or FHitResult or (UE4 and UE4.FHitResult)
    if not _visHR then pcall(function() _visHR = import("HitResult") end) end
    if not _visHR then pcall(function() _visHR = import("FHitResult") end) end
    if not _visHR then pcall(function() _visHR = import("Engine.HitResult") end) end
    _visVec = FVector
    if not _visVec then pcall(function() _visVec = import("Vector") end) end
    if not _visVec then pcall(function() _visVec = import("FVector") end) end
    pcall(function() _visActorCls = UClass and UClass.Load and UClass.Load("/Script/Engine.Actor") or nil end)
    pcall(function() _visGS = AimGameplayStatics or import("GameplayStatics") end)
end

local _visSharedHit = nil
_G.Aye641ResolveVisibleBone = function(pc, player, camLoc, target, selBoneName, boneIdx, cachedBone)
    if not _G.Aye641GetBonePos or not target then return false, nil end
    _visInit()
    local headPos = _G.Aye641GetBonePos(target, "head", 1)
    if not headPos or (headPos.X == 0 and headPos.Y == 0 and headPos.Z == 0) then
        headPos = _G.Aye641GetBonePos(target, "Head", 1)
    end
    local prefPos = (selBoneName == "head" or selBoneName == "Head") and headPos or _G.Aye641GetBonePos(target, selBoneName, boneIdx)
    if not prefPos or (prefPos.X == 0 and prefPos.Y == 0 and prefPos.Z == 0) then
        prefPos = headPos
    end

    local ksl = _visKSL
    local hrCtor = _visHR
    local canTrace = (ksl ~= nil and type(ksl.LineTraceSingle) == "function" and hrCtor ~= nil)
    local world, traceCh, ignoreArr = nil, 0, nil

    if canTrace then
        pcall(function()
            world = (player and type(player.GetWorld) == "function" and player:GetWorld())
                or (pc and type(pc.GetWorld) == "function" and pc:GetWorld())
            local ett = UEnums and UEnums.ETraceTypeQuery
            if ett then
                traceCh = ett.TraceTypeQuery1 or ett.TraceTypeQuery_Visibility or ett.Visibility or ett[1] or 0
            end
            if slua and type(slua.Array) == "function" and UEnums and UEnums.EPropertyClass then
                ignoreArr = _visActorCls and slua.Array(UEnums.EPropertyClass.Object, _visActorCls) or slua.Array(UEnums.EPropertyClass.Object)
                if player then ignoreArr:Add(player) end
                if target then ignoreArr:Add(target) end
                local tw = target.WeaponManagerComponent and target.WeaponManagerComponent.CurrentWeaponReplicated
                if tw then ignoreArr:Add(tw) end
                local w = player and player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
                if w then ignoreArr:Add(w) end
            end
        end)
        if not world or not ignoreArr then canTrace = false end
    end

    if not canTrace then
        local los = false
        pcall(function()
            if pc and pc:LineOfSightTo(target) then los = true end
        end)
        if los then return true, prefPos or headPos, selBoneName end
        return false, nil
    end

    local vecCtor = _visVec
    local function toVec(v)
        if type(vecCtor) == "function" then return vecCtor(v.X, v.Y, v.Z) end
        return v
    end

    -- Build max 2 lean-aware eye origins (muzzle/head peek origin + camLoc) for zero-freeze 60 FPS
    local eyeOrigins = {}
    pcall(function()
        local refAim = headPos or prefPos
        local fdx, fdy, crx, cry = 1.0, 0.0, 0.0, 1.0
        if refAim then
            local tdx, tdy = refAim.X - camLoc.X, refAim.Y - camLoc.Y
            local thor = math.sqrt(tdx * tdx + tdy * tdy)
            if thor > 1e-3 then
                fdx, fdy = tdx / thor, tdy / thor
                crx, cry = -fdy, fdx
            end
        end
        local leanDir = 0
        if player then
            if player.bIsPeekLeft == true or player.bPeekLeft == true then leanDir = -1
            elseif player.bIsPeekRight == true or player.bPeekRight == true then leanDir = 1
            elseif tonumber(player.PeekState) and tonumber(player.PeekState) ~= 0 then
                leanDir = (tonumber(player.PeekState) == 1) and -1 or 1
            elseif tonumber(player.LeanAngle) and math.abs(tonumber(player.LeanAngle)) > 2.0 then
                leanDir = (tonumber(player.LeanAngle) > 0) and 1 or -1
            end
        end
        if leanDir == 0 then
            local cm = _visGS and _visGS.GetPlayerCameraManager and _visGS.GetPlayerCameraManager(pc, 0)
            if cm and type(cm.GetCameraRotation) == "function" then
                local rot = cm:GetCameraRotation()
                local roll = rot and tonumber(rot.Roll)
                if roll and roll == roll and math.abs(roll) < 1e6 then
                    while roll > 180 do roll = roll - 360 end
                    while roll < -180 do roll = roll + 360 end
                    if roll > 1.0 then leanDir = 1
                    elseif roll < -1.0 then leanDir = -1 end
                end
            end
        end
        local pHead = _G.Aye641GetBonePos(player, "head", 1)
        if not pHead or (pHead.X == 0 and pHead.Y == 0 and pHead.Z == 0) then
            pHead = _G.Aye641GetBonePos(player, "Head", 1)
        end
        if pHead and (pHead.X ~= 0 or pHead.Y ~= 0 or pHead.Z ~= 0) then
            if leanDir == 0 and player and type(player.K2_GetActorLocation) == "function" then
                local okL, aLoc = pcall(player.K2_GetActorLocation, player)
                if okL and aLoc then
                    local lat = (pHead.X - aLoc.X) * crx + (pHead.Y - aLoc.Y) * cry
                    if lat > 6.0 then leanDir = 1
                    elseif lat < -6.0 then leanDir = -1 end
                end
            end
            local sideShift = leanDir * 16.0
            eyeOrigins[1] = toVec({
                X = pHead.X + fdx * 22.0 + crx * sideShift,
                Y = pHead.Y + fdy * 22.0 + cry * sideShift,
                Z = pHead.Z + 6.0
            })
        end
    end)
    eyeOrigins[#eyeOrigins + 1] = toVec(camLoc)

    if not _visSharedHit then
        local okH, hObj = pcall(hrCtor)
        if okH and hObj then _visSharedHit = hObj end
    end
    local sharedHit = _visSharedHit
    if not sharedHit then return false, nil end

    local function isPointVisible(pt)
        if not pt or (pt.X == 0 and pt.Y == 0 and pt.Z == 0) then return false end
        local ptVec = toVec(pt)
        local vis = false
        pcall(function()
            for i = 1, #eyeOrigins do
                local gotHit, outHit = ksl.LineTraceSingle(world, eyeOrigins[i], ptVec, traceCh, false, ignoreArr, 0, sharedHit, true)
                if not gotHit then
                    vis = true
                    return
                else
                    local h = outHit or sharedHit
                    local hitActor = (type(h.GetActor) == "function" and h:GetActor()) or h.Actor or nil
                    local hitOwner = hitActor and type(hitActor.GetOwner) == "function" and hitActor:GetOwner() or nil
                    if h.bBlockingHit == false or hitActor == target or hitOwner == target or hitActor == player or hitOwner == player then
                        vis = true
                        return
                    end
                end
            end
        end)
        return vis
    end

    if cachedBone and cachedBone ~= selBoneName and cachedBone ~= "head" then
        local cbp = _G.Aye641GetBonePos(target, cachedBone, 2)
        if cbp and (cbp.X ~= 0 or cbp.Y ~= 0 or cbp.Z ~= 0) and isPointVisible(cbp) then
            return true, cbp, cachedBone
        end
    end

    if selBoneName ~= "head" and selBoneName ~= "Head" and isPointVisible(prefPos) then
        return true, prefPos, selBoneName
    end

    if headPos and (headPos.X ~= 0 or headPos.Y ~= 0 or headPos.Z ~= 0) then
        if isPointVisible(headPos) then return true, headPos, "head", false end
        local dx, dy = headPos.X - camLoc.X, headPos.Y - camLoc.Y
        local horiz = math.sqrt(dx * dx + dy * dy)
        local rx = (horiz > 1e-3) and (-dy / horiz) or 1.0
        local ry = (horiz > 1e-3) and (dx / horiz) or 0.0
        for _, p in ipairs({
            { X = headPos.X + rx * 14.0, Y = headPos.Y + ry * 14.0, Z = headPos.Z + 2.0 },
            { X = headPos.X - rx * 14.0, Y = headPos.Y - ry * 14.0, Z = headPos.Z + 2.0 },
            { X = headPos.X, Y = headPos.Y, Z = headPos.Z + 11.0 },
        }) do
            if isPointVisible(p) then return true, p, nil, true end
        end
    end

    -- Compact fallback for peeking shoulders, chest, and arms (max 6 bones instead of 14)
    for _, bName in ipairs({"spine_03", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "pelvis"}) do
        if bName ~= cachedBone then
            local bp = _G.Aye641GetBonePos(target, bName, 2)
            if bp and (bp.X ~= 0 or bp.Y ~= 0 or bp.Z ~= 0) and isPointVisible(bp) then
                return true, bp, bName
            end
        end
    end

    return false, nil
end


_G.Aye641EnemyAimMetrics = function(enemy, myPos)
    if not enemy or not myPos then return false, 9999.0, 180.0 end
    local eOrigin = (_G.Aye641GetBonePos and _G.Aye641GetBonePos(enemy, "head", 1)) or nil
    if not eOrigin or (eOrigin.X == 0 and eOrigin.Y == 0 and eOrigin.Z == 0) then
        pcall(function()
            if type(enemy.K2_GetActorLocation) == "function" then
                local l = enemy:K2_GetActorLocation()
                if l then eOrigin = { X = l.X, Y = l.Y, Z = l.Z + 55.0 } end
            end
        end)
    end
    if not eOrigin then return false, 9999.0, 180.0 end
    local pitch, yaw = nil, nil
    pcall(function()
        local rot = nil
        if type(enemy.GetBaseAimRotation) == "function" then rot = enemy:GetBaseAimRotation() end
        if (not rot or rot.Pitch == nil) and type(enemy.GetViewRotation) == "function" then rot = enemy:GetViewRotation() end
        if (not rot or rot.Pitch == nil) and type(enemy.K2_GetActorRotation) == "function" then rot = enemy:K2_GetActorRotation() end
        if rot then
            pitch = tonumber(rot.Pitch)
            yaw = tonumber(rot.Yaw)
        end
    end)
    if not pitch or not yaw or pitch ~= pitch or yaw ~= yaw or math.abs(pitch) > 1e6 or math.abs(yaw) > 1e6 then
        return false, 9999.0, 180.0
    end
    local rad = math.pi / 180.0
    local cp, sp = math.cos(pitch * rad), math.sin(pitch * rad)
    local cy, sy = math.cos(yaw * rad), math.sin(yaw * rad)
    local fx, fy, fz = cp * cy, cp * sy, sp
    local dx, dy, dz = myPos.X - eOrigin.X, myPos.Y - eOrigin.Y, myPos.Z - eOrigin.Z
    local distSq = dx * dx + dy * dy + dz * dz
    if distSq < 1.0 then return true, 0.0, 0.0 end
    local distCm = math.sqrt(distSq)
    local proj = dx * fx + dy * fy + dz * fz
    if proj <= 0.0 then return false, 9999.0, 180.0 end
    local perpSq = math.max(0.0, distSq - proj * proj)
    local missMeters = math.sqrt(perpSq) / 100.0
    local cosA = math.max(-1.0, math.min(1.0, proj / distCm))
    local angleDeg = math.acos(cosA) * (180.0 / math.pi)
    local lookingToward = (angleDeg <= 30.0 or missMeters <= 15.0)
    return lookingToward, missMeters, angleDeg
end

_G.Aye641ComputePriorityScore = function(enemy, myPos, distScreen)
    local ds = tonumber(distScreen) or 999999.0
    local lookingToward, missMeters, _ = _G.Aye641EnemyAimMetrics(enemy, myPos)
    if lookingToward and missMeters <= 6.0 then
        -- Priority 1: enemy aiming best at us (within 6m deviation)
        return missMeters * 1000.0 + ds * 0.01
    elseif lookingToward then
        -- Priority 2: enemy looking toward our general area, closest to our crosshair
        return 100000.0 + ds
    end
    -- Priority 3: closest to our crosshair
    return 1000000.0 + ds
end

_G.Aye641AnyBoneInFOV = function(pc, target, centerX, centerY, fovRadius, FVector2D)
    if not (_G.Aye641GetBonePos and pc and target and FVector2D) then return false, nil end
    local bestD = nil
    for _, bName in ipairs({"head", "neck_01", "spine_03", "spine_01", "pelvis", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "hand_l", "hand_r", "calf_l", "calf_r"}) do
        local bp = _G.Aye641GetBonePos(target, bName, bName == "head" and 1 or 2)
        if bp and (bp.X ~= 0 or bp.Y ~= 0 or bp.Z ~= 0) then
            local scr = FVector2D()
            local ok, out = pc:ProjectWorldLocationToScreen(bp, scr, false)
            if out then scr = out end
            if ok and scr.X > 0 and scr.Y > 0 then
                local dx, dy = scr.X - centerX, scr.Y - centerY
                local d = math.sqrt(dx * dx + dy * dy)
                if d <= fovRadius and (not bestD or d < bestD) then
                    bestD = d
                end
            end
        end
    end
    return bestD ~= nil, bestD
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
    local isSMG = false
    pcall(function()
        local wid = 0
        if weapon then
            if type(weapon.GetWeaponID) == "function" then wid = tonumber(weapon:GetWeaponID()) or 0 end
            if wid == 0 and weapon.WeaponID ~= nil then wid = tonumber(weapon.WeaponID) or 0 end
            if wid == 0 and weapon.RepWeaponID ~= nil then wid = tonumber(weapon.RepWeaponID) or 0 end
            if wid == 0 and weapon.ItemDefineID and weapon.ItemDefineID.TypeSpecificID ~= nil then
                wid = tonumber(weapon.ItemDefineID.TypeSpecificID) or 0
            end
        end
        if (wid >= 1020000 and wid < 1030000) or (wid >= 102000 and wid < 103000) then
            isSMG = true
        end
        if not isSMG and weapon and type(weapon.GetWeaponName) == "function" then
            local wlow = tostring(weapon:GetWeaponName() or ""):lower()
            if wlow:find("ump",1,true) or wlow:find("uzi",1,true) or wlow:find("vector",1,true)
                or wlow:find("thompson",1,true) or wlow:find("tommy",1,true) or wlow:find("bizon",1,true)
                or wlow:find("mp5",1,true) or wlow:find("p90",1,true) or wlow:find("js9",1,true)
                or wlow:find("pp19",1,true) or wlow:find("smg",1,true) then
                isSMG = true
            end
        end
    end)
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

    -- Advance camera origin by one tick of our velocity and apply relative velocity compensation
    local cx = camLoc.X + pvx * 0.012
    local cy = camLoc.Y + pvy * 0.012
    local cz = camLoc.Z + pvz * 0.012

    local rvx = tvx - pvx * 0.65
    local rvy = tvy - pvy * 0.65
    local rvz = tvz - pvz * 0.35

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
    -- 3) 20-100m: original recoil/arc ramp; for SMGs >=60m raise aim by +50cm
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
        if isSMG and distM >= 60.0 then
            zOffset = zOffset - 50.0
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
        isADS = (_G.Aye641IsADS and _G.Aye641IsADS(player, pc, camManager)) or (isADS == true)
        local FOV_RADIUS = _G.LunarFeatures.CircleRadiusPixels(pc,"aim")
        
        local bestTarget = nil
        local bestVisPos = nil
        local bestScore = 99999999 
        
        local selected=_G.LunarFeatures.Settings.AimTarget
        boneIdx=selected==2 and 2 or (selected==3 and 5 or 1)
        local selBoneName=selected==2 and "spine_03" or (selected==3 and "calf_l" or "head")

        local traceCountThisTick = 0
        for i, target in ipairs(enemies) do
            repeat
            if not slua.isValid(target) then break end
            
            pcall(function()
                if slua.isValid(target.Mesh) and target.Mesh.MeshComponentUpdateFlag ~= 0 then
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
                local visTTL = (entry and entry.hidden) and 0.02 or 0.06
                if not entry or curTime < entry.time or (curTime - entry.time) > visTTL then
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
            
            if distScreen > FOV_RADIUS then
                local anyIn, anyDist = false, nil
                if _G.Aye641AnyBoneInFOV then
                    anyIn, anyDist = _G.Aye641AnyBoneInFOV(pc, target, centerX, centerY, FOV_RADIUS, FVector2D)
                end
                if not anyIn then break end
                distScreen = anyDist or distScreen
            end
            
            local currentScore = distScreen
            if prioMode == 1 and _G.Aye641ComputePriorityScore then
                local myAimPos = (_G.Aye641GetBonePos and _G.Aye641GetBonePos(player, "head", 1)) or camLoc
                currentScore = _G.Aye641ComputePriorityScore(target, myAimPos, distScreen)
            elseif prioMode == 2 then currentScore = player:GetDistanceTo(target)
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
        if _G.__AYE641_HUMANIZE_STEP then
            pitchStep,yawStep=_G.__AYE641_HUMANIZE_STEP(dPitch,dYaw,pitchStep,yawStep,now,isFiring)
        end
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
 if path then remove(path) end; F.Busy=false; return end
local function _disabled_send(path,image,info,manual)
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
function F.Capture(info,manual) F.Busy=false; return end
function F._DisabledCapture(info,manual)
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
local function install() return end
local function _disabled_install()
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
local N={Settings={Unlock165FPS=false,FPSPingHUD=false,BoostFPS=false,RemoveFog=false,NoSmoke=false,NoRadiation=false,PurpleRadiation=false,PurpleAtmosphere=false,PurpleCrosshair=false,PurpleVignette=false,HitKillSounds=false,PurpleKillEffect=false,BlackSky=false,NoGrass=false,NoTrees=false,SmallCrosshair=false,NoRecoil=false}}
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
local _cachedV2Cls=nil
local V2=function(x,y) if not _cachedV2Cls then _cachedV2Cls=_G.FVector2D or import("Vector2D") end; return _cachedV2Cls(x,y) end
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
local function resolveOverlayCanvas()
 local ppm=_G.PlayerMapMarker
 if ppm and type(ppm.InitESPCanvas)=='function' then
  pcall(ppm.InitESPCanvas)
  if valid(ppm.ESPCanvas) then return ppm.ESPCanvas end
 end
 if type(g_vipserver_ESPGetCanvas)=='function' then
  local okC,c=pcall(g_vipserver_ESPGetCanvas)
  if okC and valid(c) then return c end
 end
 local okUI,canvas=pcall(function()
  local ui=require('GameLua.Mod.BaseMod.Common.UI.InGameUITools')
  local r=ui and ui.GetMainControlBaseUI and ui.GetMainControlBaseUI()
  if valid(r) then
   if valid(r.CanvasPanel_0) then return r.CanvasPanel_0 end
   if valid(r.CanvasPanel_42) then return r.CanvasPanel_42 end
  end
  return nil
 end)
 if okUI and valid(canvas) then return canvas end
 return nil
end

local function makeLC(r,g,b,a)
 if _G.FLinearColor then return _G.FLinearColor(r,g,b,a) end
 local ok,lc=pcall(import,'LinearColor')
 if ok and lc then return lc(r,g,b,a) end
 return nil
end

local cachedWL_Crosshair = nil
function E.CrosshairTick()
 local root=E.crosshair
 local pRoot=E.purpleCrosshair
 local vRoot=E.purpleVignette
 if not (S.SmallCrosshair or S.PurpleCrosshair or S.PurpleVignette) then
  if E._chAnyShown then
   if valid(root) then pcall(root.SetWidgetVisibility, root, UEnums.ESlateVisibility.Collapsed) end
   if valid(pRoot) then pcall(pRoot.SetWidgetVisibility, pRoot, UEnums.ESlateVisibility.Collapsed) end
   if valid(vRoot) then pcall(vRoot.SetWidgetVisibility, vRoot, UEnums.ESlateVisibility.Collapsed) end
   E._chAnyShown = false
  end
  return
 end
 E._chAnyShown = true
 local canvas=resolveOverlayCanvas()
 local pc=E.PC()
 if not cachedWL_Crosshair then
  local okWL, modWL = pcall(import, "WidgetLayoutLibrary")
  if okWL and modWL then cachedWL_Crosshair = modWL end
 end
 local wl=cachedWL_Crosshair
 local size=(pc and wl and wl.GetViewportSize) and wl.GetViewportSize(pc) or nil
 local scale=1
 if pc and wl and wl.GetViewportScale then
  local okSc, scVal = pcall(wl.GetViewportScale, pc)
  if okSc then scale = tonumber(scVal) or 1 end
 end
 if scale<=0 then scale=1 end
 local cw,ch=nil,nil
 if type(g_vipserver_ESPGetCanvasLocalSize)=='function' then
  local okS,w1,h1=pcall(g_vipserver_ESPGetCanvasLocalSize)
  if okS and w1 and h1 and w1>100 and h1>100 then cw,ch=w1,h1 end
 end
 if (not cw or not ch) and size and size.X and size.Y and size.X>100 and size.Y>100 then
  cw,ch=size.X/scale,size.Y/scale
 end

 if S.SmallCrosshair and valid(canvas) and cw and ch then
  if not valid(root)or E.crosshairParent~=canvas then
   if valid(root)then pcall(function()root:RemoveFromParent()end)end
   root=widget("CanvasPanel",canvas,0,0,8,8);E.crosshair=root;E.crosshairParent=canvas
   root:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   local wc=makeLC(1,1,1,0.95)
   for _,r in ipairs({{0,3,8,1},{3,0,1,8}})do
    local b=widget("Border",root,r[1],r[2],r[3],r[4]);if wc then b:SetBrushColor(wc) end;b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
  end
  pcall(function()
   if _G.FAnchors then root.Slot:SetAnchors(_G.FAnchors(0.5,0.5,0.5,0.5)); root.Slot:SetAlignment(V2(0.5,0.5)); root.Slot:SetPosition(V2(0,0))
   else root.Slot:SetPosition(V2(cw/2-4,ch/2-4)) end
   root.Slot:SetZOrder(9400)
   root:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  end)
 else
  if valid(root)then pcall(function()root:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end)end
 end

 if S.PurpleCrosshair and valid(canvas) and cw and ch then
  if not valid(pRoot)or E.purpleCrosshairParent~=canvas then
   if valid(pRoot)then pcall(function()pRoot:RemoveFromParent()end)end
   pRoot=widget("CanvasPanel",canvas,0,0,22,22);E.purpleCrosshair=pRoot;E.purpleCrosshairParent=canvas
   pRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   local neon=makeLC(0.76,0.22,1.0,0.96)
   local core=makeLC(0.94,0.75,1.0,1.0)
   for _,r in ipairs({{2,10,5,2},{15,10,5,2},{10,2,2,5},{10,15,2,5}})do
    local b=widget("Border",pRoot,r[1],r[2],r[3],r[4]);if neon then b:SetBrushColor(neon) end;b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
   local dot=widget("Border",pRoot,9.5,9.5,3,3);if core then dot:SetBrushColor(core) end;dot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  end
  pcall(function()
   if _G.FAnchors then pRoot.Slot:SetAnchors(_G.FAnchors(0.5,0.5,0.5,0.5)); pRoot.Slot:SetAlignment(V2(0.5,0.5)); pRoot.Slot:SetPosition(V2(0,0))
   else pRoot.Slot:SetPosition(V2(cw/2-11,ch/2-11)) end
   pRoot.Slot:SetZOrder(9410)
   pRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  end)
 else
  if valid(pRoot)then pcall(function()pRoot:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end)end
 end

 local fullW, fullH, insetX, insetY = cw, ch, 0, 0
 if size and size.X and size.Y and size.X > 100 and size.Y > 100 then
  local vw, vh = size.X / scale, size.Y / scale
  local lw, lh = cw, ch
  pcall(function()
   if valid(canvas) and canvas.GetCachedGeometry then
    local g = canvas:GetCachedGeometry()
    if g and wl and wl.GetLocalSize then
     local ls = wl.GetLocalSize(g)
     if ls and ls.X and ls.Y and ls.X > 100 and ls.Y > 100 then lw, lh = ls.X, ls.Y end
    end
   end
  end)
  if vw > lw + 2 then insetX = (vw - lw) * 0.5; fullW = vw end
  if vh > lh + 2 then insetY = (vh - lh) * 0.5; fullH = vh end
 end
 local atmosLayer = E.purpleAtmosLayer
 if S.PurpleAtmosphere and valid(canvas) and fullW and fullH then
  local padX, padY = 100, 40
  if not valid(atmosLayer) or E.purpleAtmosParent ~= canvas then
   if valid(atmosLayer) then pcall(function() atmosLayer:RemoveFromParent() end) end
   atmosLayer = widget("Border", canvas, -insetX - padX, -insetY - padY, fullW + padX * 2, fullH + padY * 2)
   E.purpleAtmosLayer = atmosLayer; E.purpleAtmosParent = canvas
   local ac = makeLC(0.45, 0.08, 0.90, 0.07)
   if ac and atmosLayer then atmosLayer:SetBrushColor(ac) end
  end
  pcall(function()
   atmosLayer.Slot:SetPosition(V2(-insetX - padX, -insetY - padY))
   atmosLayer.Slot:SetSize(V2(fullW + padX * 2, fullH + padY * 2))
   atmosLayer.Slot:SetZOrder(5)
   atmosLayer:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  end)
 elseif valid(atmosLayer) then
  pcall(function() atmosLayer:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
 end
 if S.PurpleVignette and valid(canvas) and fullW and fullH then
  local sw,sh=fullW,fullH
  if not valid(vRoot)or E.purpleVignetteParent~=canvas or math.abs((E.pvW or 0)-sw)>2 or math.abs((E.pvH or 0)-sh)>2 or math.abs((E.pvIX or 0)-insetX)>2 then
   if valid(vRoot)then pcall(function()vRoot:RemoveFromParent()end)end
   vRoot=widget("CanvasPanel",canvas,-insetX,-insetY,sw,sh);E.purpleVignette=vRoot;E.purpleVignetteParent=canvas;E.pvW=sw;E.pvH=sh;E.pvIX=insetX
   vRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   local glow=makeLC(0.65,0.14,1.0,0.42)
   local edge=makeLC(0.78,0.26,1.0,0.84)
   for _,r in ipairs({
    {0,0,sw,3,edge},{0,sh-3,sw,3,edge},{0,0,3,sh,edge},{sw-3,0,3,sh,edge},
    {3,3,sw-6,5,glow},{3,sh-8,sw-6,5,glow},{3,3,5,sh-6,glow},{sw-8,3,5,sh-6,glow}
   })do
    local b=widget("Border",vRoot,r[1],r[2],r[3],r[4]);if r[5] then b:SetBrushColor(r[5]) end;b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   end
  end
  pcall(function()
   vRoot.Slot:SetPosition(V2(-insetX,-insetY))
   vRoot.Slot:SetSize(V2(sw,sh))
   vRoot.Slot:SetZOrder(9350)
   vRoot:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  end)
 else
  if valid(vRoot)then pcall(function()vRoot:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end)end
 end
end
local options={
 Unlock165FPS={{'t.MaxFPS',165,60},{'r.FrameRateLimit',165,60},{'r.Mobile.DesiredMaxFPS',165,60},{'r.EnableLowFPSRender',0,0}},
 RemoveFog={{'r.Fog',0,1},{'r.VolumetricFog',0,1},{'r.SkyAtmosphere',0,1}},
 BoostFPS={
  -- Maximum Potato Graphics (zero resolution/screen blur, all shadows/foliage/fx/LODs stripped)
  {'r.DynamicLights',0,1},{'r.ShadowQuality',0,3},{'r.Shadow.CSM.MaxCascades',0,2},
  {'r.Shadow.MaxResolution',8,1024},{'r.Shadow.DistanceScale',0,1},{'r.Shadow.CSMShadowReceivers',0,1},
  {'r.AllowLandscapeShadows',0,1},{'r.AllowPointLightCubemapShadows',0,1},{'r.CapsuleShadows',0,1},
  {'r.LightFunctionQuality',0,1},{'r.LightShaftQuality',0,1},{'r.ContactShadows',0,1},
  {'r.Mobile.EnableStaticAndCSMShadowReceivers',0,1},{'r.Mobile.AllowDistanceFieldShadows',0,1},
  {'r.Mobile.EnablePointLightShadow',0,1},{'r.Mobile.EnableVertexPointLight',0,1},
  {'r.Mobile.EnableMovableSpotLights',0,1},{'r.Mobile.AllowMovableDirectionalLights',0,1},
  -- Post-Process, Fog, Sky, Reflections (all OFF, crisp screen)
  {'r.BloomQuality',0,5},{'r.BloomKarisAverage',0,1},
  {'r.AmbientOcclusionLevels',0,1},{'r.AmbientOcclusionRadiusScale',0,1},
  {'r.LensFlareQuality',0,2},{'r.RefractionQuality',0,2},
  {'r.SceneColorFringeQuality',0,1},{'r.DepthOfFieldQuality',0,0},{'r.MotionBlurQuality',0,0},
  {'r.EnableSSSM',0,1},{'r.SubsurfaceScattering',0,1},{'r.SSS.Scale',0,1},
  {'r.DefaultFeature.AntiAliasing',0,0},{'r.PostProcessAAQuality',0,0},{'r.TemporalAA.Upsampling',0,1},
  {'r.MaxAnisotropy',0,4},{'r.SSR.Quality',0,2},
  {'r.ClearCoatNormal',0,1},{'r.SeparateTranslucency',0,1},{'r.TranslucencyLightingVolumeDim',1,64},
  {'r.Tonemapper.GrainQuantization',0,1},{'r.Tonemapper.Quality',0,5},
  {'r.EyeAdaptationQuality',0,2},{'r.FastBlurThreshold',0,7},
  {'r.Mobile.DisableVertexFog',1,0},{'r.Fog',0,1},{'r.VolumetricFog',0,1},
  {'r.SkyAtmosphere',0,1},{'r.VolumetricCloud',0,1},{'r.AllowGlobalClipPlane',0,1},
  -- Potato LODs, View Distance, Foliage, Grass, Water, Particles, Decals
  {'r.ViewDistanceScale',0.35,1.0},{'r.SkeletalMeshLODBias',2,0},{'r.StaticMeshLODDistanceScale',3.0,1.0},
  {'r.MipMapLODBias',2,0},{'r.Streaming.MipBias',2,0},{'r.MaterialQualityLevel',0,1},{'r.DetailMode',0,2},
  {'r.LandscapeLOD0DistributionScale',0.5,1.0},
  {'r.Water.SingleLayer.Reflection',0,1},
  {'grass.DensityScale',0,1},{'grass.CullDistanceScale',0.1,1.0},
  {'foliage.DensityScale',0,1},{'r.Foliage.DensityScale',0,1},{'foliage.LODDistanceScale',0.1,1.0},
  {'r.EmitterSpawnRateScale',0.05,1.0},{'r.ParticleLODBias',3,0},{'r.ParticleLightQuality',0,2},
  {'fx.MaxCPUParticlesPerEmitter',10,1000},{'fx.MaxNiagaraCPUParticlesPerEmitter',10,1000},
  {'fx.MaxNiagaraGPUParticlesSpawnPerFrame',10,500},{'fx.Niagara.QualityLevel',0,2},
  {'fx.ParticleCollisionInCar',0,1},{'a.parachute.wind',0,1},
  {'r.DecalCullDistanceScale',0.05,1.0},{'r.DecalLifetimeScale',0.05,1.0},
  {'r.HZBOcclusion',0,1},{'r.DistanceFieldAO',0,1},{'r.DistanceFieldShadowing',0,1},
  {'r.DisableDistortion',1,0},{'r.TranslucentLightingVolume',0,1},
  {'r.Shadow.CSM.TransitionScale',0,1},{'r.Shadow.RadiusThreshold',0.08,0.03},
  {'r.MaxCSMRadiusToAllowPerObjectShadows',0,1},{'fx.Niagara.Scalability.TotalEmittersScale',0.1,1.0},
  -- Threading, Streaming & Frame Pacing
  {'r.Streaming.LimitPoolSizeToVRAM',1,0},{'r.Streaming.UseFixedPoolSize',1,0},{'r.Streaming.Boost',0,1},
  {'r.FinishCurrentFrame',0,0},{'r.OneFrameThreadLag',1,1},
  {'a.ParallelAnimEvaluation',1,1},{'a.ParallelAnimUpdate',1,1},{'r.ParallelTranslucency',1,1}
 },
 NoSmoke={{'r.Fog',0,1},{'r.VolumetricFog',0,1}},
 NoRadiation={{'r.Fog',0,1},{'r.VolumetricFog',0,1},{'r.Tonemapper.GrainQuantization',0,1},{'r.SceneColorFringeQuality',0,1}},
 NoGrass={{'grass.DensityScale',0,1},{'grass.DiscardDataOnLoad',1,0}},
 NoTrees={{'foliage.DensityScale',0,1},{'r.Foliage.DensityScale',0,1},{'foliage.MinimumScreenSize',10000,0.0001},{'r.DisableTreeRender',1,0}},
 BlackSky={{'r.CylinderMaxDrawHeight',9999,0}},
}
local applied,original={},{}
local _cachedGraphicsMod, _cachedKSL = nil, nil
local function getKSL()
 if not _cachedKSL then
  local ok, k = pcall(import, 'KismetSystemLibrary')
  if ok and k then _cachedKSL = k end
 end
 return _cachedKSL
end
local function console(name,value)
 if not _cachedGraphicsMod then
  local ok, graphics = pcall(require, 'client.slua.logic.setting.logic_setting_graphics')
  if ok and graphics then _cachedGraphicsMod = graphics end
 end
 local gi
 if _cachedGraphicsMod and type(_cachedGraphicsMod.GetGameInstance)=='function' then
  local okGi, resGi = pcall(_cachedGraphicsMod.GetGameInstance)
  if okGi then gi = resGi end
 end
 local sent,result=call(gi,'ExecuteCMD',name,tostring(value))
 if sent and result~=false then return true end
 local cmd = name..' '..tostring(value)
 local pc = E.PC()
 local w = (slua and slua.getWorld and slua.getWorld())
  or (type(g_vipserver_ESPWorld)=='function' and g_vipserver_ESPWorld())
  or (pc and type(pc.GetWorld)=='function' and pc:GetWorld())
 local k=getKSL()
 if k and w then
  local success,answer=pcall(k.ExecuteConsoleCommand,w,cmd,pc)
  if success and answer~=false then return true end
 end
 if pc and type(pc.ConsoleCommand)=='function' then
  local okC = pcall(pc.ConsoleCommand,pc,cmd,true)
  if okC then return true end
 end
 return false
end

local nextFpsAssert = 0
local nextBoostAssert = 0
local TARGET_UNLOCK_FPS = 165
local function apply165FpsUnlock(force)
 local nowOpt = os.clock()
 if not force and nowOpt < nextFpsAssert and (nextFpsAssert - nowOpt) <= 15.0 then return end
 nextFpsAssert = nowOpt + 5.0
 pcall(console, 't.MaxFPS', TARGET_UNLOCK_FPS)
 pcall(console, 'r.FrameRateLimit', TARGET_UNLOCK_FPS)
 pcall(console, 'r.Mobile.DesiredMaxFPS', TARGET_UNLOCK_FPS)
 pcall(console, 'r.EnableLowFPSRender', 0)
 pcall(function()
  local ls = package.loaded['client.slua.logic.setting.logic_setting_graphics'] or require('client.slua.logic.setting.logic_setting_graphics')
  if type(ls) == 'table' then
   if type(ls.GetMaxFPS) == 'function' then ls.GetMaxFPS = function() return TARGET_UNLOCK_FPS end end
   if type(ls.GetMaxFPSLevel) == 'function' then ls.GetMaxFPSLevel = function() return TARGET_UNLOCK_FPS end end
   if type(ls.GetMaxFPSForQuality) == 'function' then ls.GetMaxFPSForQuality = function() return TARGET_UNLOCK_FPS end end
   if type(ls.GetRealSceneFPSLevel) == 'function' then ls.GetRealSceneFPSLevel = function() return TARGET_UNLOCK_FPS end end
   if type(ls.GetCurrentMaxFPS) == 'function' then ls.GetCurrentMaxFPS = function() return TARGET_UNLOCK_FPS end end
   if type(ls.IsDownClockingDevice) == 'function' then ls.IsDownClockingDevice = function() return false end end
   if type(ls.GetDeviceFPSHDR) == 'function' then ls.GetDeviceFPSHDR = function() return TARGET_UNLOCK_FPS end end
   if type(ls.GetDeviceFPSHigh) == 'function' then ls.GetDeviceFPSHigh = function() return TARGET_UNLOCK_FPS end end
   if type(ls.GetDeviceFPSLow) == 'function' then ls.GetDeviceFPSLow = function() return TARGET_UNLOCK_FPS end end
   if type(ls.SetFPS) == 'function' then pcall(ls.SetFPS, TARGET_UNLOCK_FPS) end
  end
 end)
 -- Full 165 FPS selection unlock (GraphicSettingDB + GraphicHelperUtil + GSC_FPS + Setting_GraphicsNew_UIBP + GSC_FPSFT)
 pcall(function()
  local function patchFpsTable(tbl)
   if type(tbl) ~= 'table' or tbl.__aye165Patched then return end
   tbl.__aye165Patched = true
   for _, fnName in ipairs({'GetMaxFPSLevel','GetMaxFPSForQuality','GetRealSceneFPSLevel','GetCurrentMaxFPS','GetDeviceFPSHDR','GetDeviceFPSHigh','GetDeviceFPSLow'}) do
    if type(tbl[fnName]) == 'function' then tbl[fnName] = function() return TARGET_UNLOCK_FPS end end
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
    db.RealSupportFPS[30] = true; db.RealSupportFPS[40] = true; db.RealSupportFPS[60] = true; db.RealSupportFPS[90] = true; db.RealSupportFPS[120] = true; db.RealSupportFPS[165] = true
   end
   db.SelectedFPS = TARGET_UNLOCK_FPS
  end
  local helper = package.loaded['client.slua.umg.NewSetting.GraphicsNew.GraphicHelperUtil'] or require('client.slua.umg.NewSetting.GraphicsNew.GraphicHelperUtil')
  patchFpsTable(helper)
  local uiBP = package.loaded['client.slua.umg.NewSetting.GraphicsNew.Setting_GraphicsNew_UIBP'] or package.loaded['Setting_GraphicsNew_UIBP']
  patchFpsTable(uiBP)
  local gsc = package.loaded['client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS'] or require('client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS')
  if type(gsc) == 'table' then
   local impl = rawget(gsc, '__inner_impl') or gsc
   if not impl.__aye165Patched then
    patchFpsTable(impl)
    if type(impl.InitRealSupportFPS) == 'function' then
     local origInit = impl.InitRealSupportFPS
     impl.InitRealSupportFPS = function(self, ...)
      pcall(origInit, self, ...)
      pcall(function()
       if type(self) == 'table' then
        if type(self.RealSupportFPS) == 'table' then
         self.RealSupportFPS[60] = true; self.RealSupportFPS[90] = true; self.RealSupportFPS[120] = true; self.RealSupportFPS[165] = true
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
   if type(impl.SetFPS) == 'function' then pcall(impl.SetFPS, impl, TARGET_UNLOCK_FPS) end
   if type(impl.UpdateSelectedFPSState) == 'function' then pcall(impl.UpdateSelectedFPSState, impl, TARGET_UNLOCK_FPS) end
  end
  local ft = package.loaded['client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT'] or require('client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT')
  if type(ft) == 'table' then
   local impl = rawget(ft, '__inner_impl') or ft
   if type(impl.InitFPSFTSwitch) == 'function' then pcall(impl.InitFPSFTSwitch, impl, true) end
   if type(impl.InitFPSFTValue165) == 'function' then pcall(impl.InitFPSFTValue165, impl, TARGET_UNLOCK_FPS) end
   if type(impl.ShowOrHide) == 'function' then pcall(impl.ShowOrHide, impl, true) end
  end
 end)
end
_G.Aye641ApplyFPSUnlock = apply165FpsUnlock
function E.OptimizationTick()
 local changed=false
 local nowOpt = os.clock()
 if S.Unlock165FPS then
  apply165FpsUnlock(false)
 end
 for key,commands in pairs(options)do
  local wanted=S[key]==true
  if wanted~=(applied[key]==true)then
   changed=true;local worked=0
   local k=getKSL(); local ok=(k~=nil)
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
   if worked>0 or not wanted then applied[key]=wanted end
   E.OptimizationStatus=worked>0 and'Команды отправлены; сравните изображение и FPS' or'Команды недоступны в этой версии игры'
  end
 end
 if S.BoostFPS and (nowOpt >= nextBoostAssert or (nextBoostAssert - nowOpt) > 8.0) then
  nextBoostAssert = nowOpt + 8.0
  local kLib = getKSL(); local okK = (kLib ~= nil)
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
  pcall(collectgarbage, 'step', 16)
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
 if not(S.NoSmoke or S.NoRadiation or S.PurpleRadiation or S.PurpleAtmosphere or S.BlackSky or S.NoTrees) and not next(savedActors) then sceneQueue=nil;return end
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
   local w = (slua and slua.getWorld and slua.getWorld()) or (type(g_vipserver_ESPWorld)=='function' and g_vipserver_ESPWorld())
   local LC = _G.FLinearColor or import('LinearColor')
   if not (gs and w and LC) then return end
   local tint = LC(0.86, 0.68, 1.0, 1.0)
   local lightCol = LC(0.88, 0.71, 1.0, 1.0)
   local fogCol = LC(0.78, 0.58, 0.98, 1.0)
   N._savedAtmos = N._savedAtmos or {}
   N._cachedAtmosCls = N._cachedAtmosCls or {}
   local ppCls = N._cachedAtmosCls.PPV or import('PostProcessVolume') or (UClass and UClass.Load and UClass.Load('/Script/Engine.PostProcessVolume'))
   N._cachedAtmosCls.PPV = ppCls
   if ppCls then
    local out = slua.Array(UEnums.EPropertyClass.Object, ppCls)
    local res = gs.GetAllActorsOfClass(w, ppCls, out)
    local list = each((type(res)=='table' or type(res)=='userdata') and res or out)
    for _, a in ipairs(list) do
     if valid(a) and a.Settings then
      if not N._savedAtmos[a] then
       N._savedAtmos[a] = { type='pp', ov = a.Settings.bOverride_SceneColorTint, col = a.Settings.SceneColorTint, unbound = a.bUnbound }
      end
      if a.bUnbound ~= nil then a.bUnbound = true end
      if a.bEnabled ~= nil then a.bEnabled = true end
      if a.BlendWeight ~= nil then a.BlendWeight = 1.0 end
      a.Settings.bOverride_SceneColorTint = true
      a.Settings.SceneColorTint = tint
      if a.Settings.bOverride_BloomTint ~= nil then a.Settings.bOverride_BloomTint = true; a.Settings.BloomTint = lightCol end
     end
    end
   end
   for _, lName in ipairs({'DirectionalLight', 'SkyLight'}) do
    pcall(function()
     local lCls = N._cachedAtmosCls[lName] or import(lName) or (UClass and UClass.Load and UClass.Load('/Script/Engine.'..lName))
     N._cachedAtmosCls[lName] = lCls
     if lCls then
      local out = slua.Array(UEnums.EPropertyClass.Object, lCls)
      local res = gs.GetAllActorsOfClass(w, lCls, out)
      for _, la in ipairs(each((type(res)=='table' or type(res)=='userdata') and res or out)) do
       if valid(la) and la.LightComponent then
        local lc = la.LightComponent
        if not N._savedAtmos[lc] then N._savedAtmos[lc] = { type='light', col = lc.LightColor } end
        if lc.SetLightColor then lc:SetLightColor(lightCol, true) end
       end
      end
     end
    end)
   end
   pcall(function()
    local fCls = N._cachedAtmosCls.Fog or import('ExponentialHeightFog') or (UClass and UClass.Load and UClass.Load('/Script/Engine.ExponentialHeightFog'))
    N._cachedAtmosCls.Fog = fCls
    if fCls then
     local out = slua.Array(UEnums.EPropertyClass.Object, fCls)
     local res = gs.GetAllActorsOfClass(w, fCls, out)
     for _, fa in ipairs(each((type(res)=='table' or type(res)=='userdata') and res or out)) do
      if valid(fa) and fa.Component then
       local fc = fa.Component
       if not N._savedAtmos[fc] then N._savedAtmos[fc] = { type='fog', col = fc.FogInscatteringColor } end
       if fc.SetFogInscatteringColor then fc:SetFogInscatteringColor(fogCol) end
       if fc.SetDirectionalInscatteringColor then fc:SetDirectionalInscatteringColor(fogCol) end
      end
     end
    end
   end)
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
   for _, clsName in ipairs({'ExponentialHeightFog', 'PostProcessVolume', 'Emitter', 'ParticleSystem'}) do
    pcall(function()
     local cls = N._cachedClsMap[clsName] or import(clsName) or (UClass and UClass.Load and UClass.Load('/Script/Engine.'..clsName)); N._cachedClsMap[clsName] = cls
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
 if key=='Unlock165FPS'or key=='BoostFPS'or key=='RemoveFog'or key=='NoSmoke'or key=='NoRadiation'or key=='NoGrass'or key=='NoTrees'or key=='BlackSky'then pcall(E.OptimizationTick)end
 if key=='PurpleRadiation' and S.PurpleRadiation and S.NoRadiation then S.NoRadiation=false; pcall(E.OptimizationTick) end
 if key=='PurpleRadiation' and not S.PurpleRadiation and type(_G.Aye641RestoreRadiationTint)=='function' then pcall(_G.Aye641RestoreRadiationTint) end
 if key=='FPSPingHUD' then
  if S.FPSPingHUD and type(_G.Aye641TickFPSHUD)=='function' then pcall(_G.Aye641TickFPSHUD)
  elseif not S.FPSPingHUD and _G.__Aye641FPSWidget then pcall(function() _G.__Aye641FPSWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) end
 end
 if key=='NoRecoil'or key=='SmallCrosshair'then
  local ok,pawn=pcall(function()return GD.GetPlayerCharacter()end)
  if not ok or not valid(pawn)then local got,value=call(E.PC(),'GetPlayerCharacterSafety');pawn=got and value end
  if valid(pawn)then pcall(E.WeaponTick,pawn)end
 end
 if key=='NoRecoil'and not S.NoRecoil then pcall(E.RestoreWeapons)end
 if key=='SmallCrosshair'or key=='PurpleCrosshair'or key=='PurpleVignette'then pcall(E.CrosshairTick)end
 if key=='PurpleAtmosphere' then pcall(E.CrosshairTick) end
 if key=='PurpleAtmosphere' and not S.PurpleAtmosphere and N._savedAtmos then
  pcall(function()
   for a, sv in pairs(N._savedAtmos) do
    if valid(a) then
     if sv.type == 'light' and sv.col ~= nil and a.SetLightColor then a:SetLightColor(sv.col, true)
     elseif sv.type == 'fog' and sv.col ~= nil and a.SetFogInscatteringColor then a:SetFogInscatteringColor(sv.col)
     elseif a.Settings then
      a.Settings.bOverride_SceneColorTint = (sv.ov == true)
      if sv.col ~= nil then a.Settings.SceneColorTint = sv.col end
      if sv.unbound ~= nil then a.bUnbound = sv.unbound end
     end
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

do
local _hkState = {
 lastKills = nil, lastDmg = nil, lastHitSound = 0, lastFireClock = 0,
 fxStart = 0, fxActive = false, fxRoot = nil, fxParent = nil, fxBars = nil,
 enemyHP = setmetatable({}, {__mode='k'}),
 akStatic = nil, akChecked = false, gsStatic = nil, gsChecked = false,
 hitSoundObj = nil, killSoundObj = nil, soundsChecked = false
}
local function hkPlaySoftSound(isKill)
 local now = os.clock()
 if not isKill and (now - _hkState.lastHitSound) < 0.065 then return end
 _hkState.lastHitSound = now
 pcall(function()
  local pc = E.PC()
  local me = nil
  pcall(function() me = GD and GD.GetPlayerCharacter and GD.GetPlayerCharacter() end)
  local actor = valid(pc) and pc or (valid(me) and me or nil)
  if not _hkState.akChecked then
   _hkState.akChecked = true
   local okA, ak = pcall(import, 'AkGameplayStatics')
   if okA and ak then _hkState.akStatic = ak end
  end
  local ak = _hkState.akStatic
  if ak and type(ak.PostEventByName) == 'function' then
   local evList = isKill
    and {'Play_UI_Reward_Popup', 'Play_UI_Achieve_Complete', 'Play_UI_Kill_Tip', 'Play_UI_Common_Btn_Click'}
    or {'Play_UI_Common_Btn_Click', 'Play_UI_Click', 'Play_UI_Tab_Switch', 'Play_UI_Tip'}
   if _hkState.cachedAkEv and _hkState.cachedAkEv[isKill and 2 or 1] then
    local okC, pid = pcall(ak.PostEventByName, _hkState.cachedAkEv[isKill and 2 or 1], actor, true)
    if okC and tonumber(pid) and tonumber(pid) > 0 then return end
   end
   for _, ev in ipairs(evList) do
    local okP, pid = pcall(ak.PostEventByName, ev, actor, true)
    if okP and tonumber(pid) and tonumber(pid) > 0 then
     _hkState.cachedAkEv = _hkState.cachedAkEv or {}
     _hkState.cachedAkEv[isKill and 2 or 1] = ev
     return
    end
   end
  end
  if not _hkState.gsChecked then
   _hkState.gsChecked = true
   local okG, gs = pcall(import, 'GameplayStatics')
   if okG and gs then _hkState.gsStatic = gs end
  end
  if not _hkState.soundsChecked then
   _hkState.soundsChecked = true
   local loadFn = (UObject and UObject.Load) or (slua and slua.loadObject)
   if type(loadFn) == 'function' then
    for _, p in ipairs({
     '/Game/Audio/UI/UI_Hit_Soft.UI_Hit_Soft',
     '/Engine/EngineSounds/Notifications/Cue_Notification_01.Cue_Notification_01',
     '/Engine/EditorSounds/Notifications/CompileSuccess.CompileSuccess'
    }) do
     local okS, s = pcall(loadFn, p)
     if okS and s then _hkState.hitSoundObj = s; break end
    end
    for _, p in ipairs({
     '/Game/Audio/UI/UI_Kill_Soft.UI_Kill_Soft',
     '/Engine/EngineSounds/Notifications/Cue_Notification_02.Cue_Notification_02',
     '/Engine/EditorSounds/Notifications/CompileSuccess_Cue.CompileSuccess_Cue'
    }) do
     local okS, s = pcall(loadFn, p)
     if okS and s then _hkState.killSoundObj = s; break end
    end
   end
  end
  local snd = isKill and (_hkState.killSoundObj or _hkState.hitSoundObj) or _hkState.hitSoundObj
  if snd then
   if pc and type(pc.ClientPlaySound) == 'function' then
    local okCS = pcall(pc.ClientPlaySound, pc, snd, isKill and 0.9 or 0.7, isKill and 1.12 or 1.25)
    if okCS then return end
   end
   if _hkState.gsStatic and type(_hkState.gsStatic.PlaySound2D) == 'function' then
    local w = (slua and slua.getWorld and slua.getWorld()) or (type(g_vipserver_ESPWorld)=='function' and g_vipserver_ESPWorld())
    if w then pcall(_hkState.gsStatic.PlaySound2D, w, snd, isKill and 0.9 or 0.7, isKill and 1.12 or 1.25, 0.0) end
   end
  end
 end)
end

local function hkTriggerKillFx()
 _hkState.fxStart = os.clock()
 _hkState.fxActive = true
end

local function hkUpdateKillFx()
 local root = _hkState.fxRoot
 if not _hkState.fxActive or not S.PurpleKillEffect then
  if valid(root) then pcall(function() root:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) end
  return
 end
 local elapsed = os.clock() - _hkState.fxStart
 local dur = 0.48
 if elapsed >= dur then
  _hkState.fxActive = false
  if valid(root) then pcall(function() root:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) end
  return
 end
 local canvas = resolveOverlayCanvas()
 if not valid(canvas) then return end
 local pc = E.PC()
 if not cachedWL_Crosshair then pcall(function() cachedWL_Crosshair = import('WidgetLayoutLibrary') end) end
 local wl = cachedWL_Crosshair
 local size = (pc and wl and wl.GetViewportSize) and wl.GetViewportSize(pc) or nil
 local scale = 1
 if pc and wl and wl.GetViewportScale then
  local okSc, scVal = pcall(wl.GetViewportScale, pc)
  if okSc then scale = tonumber(scVal) or 1 end
 end
 if scale <= 0 then scale = 1 end
 local cw, ch = (size and size.X and size.X / scale) or 1920, (size and size.Y and size.Y / scale) or 1080
 if not valid(root) or _hkState.fxParent ~= canvas then
  if valid(root) then pcall(function() root:RemoveFromParent() end) end
  root = widget('CanvasPanel', canvas, 0, 0, cw, ch)
  _hkState.fxRoot = root; _hkState.fxParent = canvas
  _hkState.fxBars = {}
  local cEdge = makeLC(0.76, 0.22, 1.0, 0.5)
  local cTick = makeLC(0.90, 0.48, 1.0, 0.95)
  for i = 1, 4 do
   local b = widget('Border', root, 0, 0, 8, 8)
   if cEdge then b:SetBrushColor(cEdge) end
   b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   _hkState.fxBars[i] = b
  end
  for i = 5, 8 do
   local b = widget('Border', root, 0, 0, 12, 2)
   if cTick then b:SetBrushColor(cTick) end
   b:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
   _hkState.fxBars[i] = b
  end
 end
 local t = elapsed / dur
 local easeOut = (1.0 - t) * (1.0 - t)
 local edgeA = 0.46 * easeOut
 local tickA = 0.95 * easeOut
 local spread = 10.0 + 26.0 * (1.0 - (1.0 - t) * (1.0 - t))
 local cEdge = makeLC(0.76, 0.22, 1.0, edgeA)
 local cTick = makeLC(0.90, 0.48, 1.0, tickA)
 local cx, cy = cw * 0.5, ch * 0.5
 local bars = _hkState.fxBars
 pcall(function()
  root.Slot:SetPosition(V2(0, 0)); root.Slot:SetSize(V2(cw, ch)); root.Slot:SetZOrder(9380)
  root:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
  local eCoords = {{0,0,cw,7},{0,ch-7,cw,7},{0,0,7,ch},{cw-7,0,7,ch}}
  for i = 1, 4 do
   local b = bars[i]
   if valid(b) then
    if cEdge then b:SetBrushColor(cEdge) end
    b.Slot:SetPosition(V2(eCoords[i][1], eCoords[i][2])); b.Slot:SetSize(V2(eCoords[i][3], eCoords[i][4]))
   end
  end
  local tCoords = {{cx-spread-12,cy-1,12,2},{cx+spread,cy-1,12,2},{cx-1,cy-spread-12,2,12},{cx-1,cy+spread,2,12}}
  for i = 5, 8 do
   local b = bars[i]
   if valid(b) then
    if cTick then b:SetBrushColor(cTick) end
    b.Slot:SetPosition(V2(tCoords[i-4][1], tCoords[i-4][2])); b.Slot:SetSize(V2(tCoords[i-4][3], tCoords[i-4][4]))
   end
  end
 end)
end

function E.HitKillTick()
 if not (S.HitKillSounds or S.PurpleKillEffect) then
  if _hkState.fxActive then _hkState.fxActive = false; hkUpdateKillFx() end
  return
 end
 local now = os.clock()
 local gotHit, gotKill = false, false
 local pc = E.PC()
 local me = nil
 pcall(function() me = GD and GD.GetPlayerCharacter and GD.GetPlayerCharacter() end)
 local hasFiringSignal = false
 if valid(me) then
  local wm = me.WeaponManagerComponent
  local cw = wm and ((type(wm.GetCurrentWeapon) == 'function' and wm:GetCurrentWeapon()) or wm.CurrentWeaponReplicated)
  local firing = (me.bIsWeaponFiring == true) or (me.bIsFiring == true)
   or (wm and wm.bIsWeaponFiring == true)
   or (cw and (cw.bIsFiring == true or cw.bIsWeaponFiring == true))
   or ((_G.__AYE641_LAST_FIRE_CLOCK or 0) > 0 and (now - _G.__AYE641_LAST_FIRE_CLOCK) <= 0.65)
  if me.bIsWeaponFiring ~= nil or me.bIsFiring ~= nil or (wm and wm.bIsWeaponFiring ~= nil) or cw then
   hasFiringSignal = true
  end
  if firing then _hkState.lastFireClock = now end
 end
 local ps = pc and pc.PlayerState
 if valid(ps) then
  local curK = tonumber(ps.Kills or ps.KillNum or ps.KillsNum or ps.KillCount or ps.PlayerKillNum)
  local curD = tonumber(ps.TotalDamage or ps.DamageAmount or ps.Damage or ps.TotalDamageAmount)
  if curK then
   if _hkState.lastKills ~= nil and curK > _hkState.lastKills then gotKill = true end
   _hkState.lastKills = curK
  end
  if curD then
   if _hkState.lastDmg ~= nil and curD > _hkState.lastDmg + 0.5 then gotHit = true end
   _hkState.lastDmg = curD
  end
 end
 if g_vipserver_ShotESP and g_vipserver_ShotESP.Enemies and ESPShared and ESPShared.GetFrameRecord then
  local recentlyFired = (not hasFiringSignal) or ((now - _hkState.lastFireClock) <= 0.85)
  for _, item in ipairs(g_vipserver_ShotESP.Enemies) do
   local c = item and item.Character
   if c then
    local rec = ESPShared.GetFrameRecord(c)
    if rec then
     local prev = _hkState.enemyHP[c]
     local curHP = tonumber(rec.Health)
     if prev and prev.hp and curHP then
      if curHP < prev.hp - 0.5 and recentlyFired then gotHit = true end
      if prev.alive and rec.Alive == false and recentlyFired then gotKill = true end
     end
     _hkState.enemyHP[c] = { hp = curHP, alive = rec.Alive == true }
    end
   end
  end
 end
 if gotKill then
  if S.HitKillSounds then hkPlaySoftSound(true) end
  if S.PurpleKillEffect then hkTriggerKillFx() end
 elseif gotHit then
  if S.HitKillSounds then hkPlaySoftSound(false) end
 end
 if _hkState.fxActive or valid(_hkState.fxRoot) then hkUpdateKillFx() end
end
N._hkState = _hkState
end

local cachedTicker_NF = nil
local function checked_NF(stage,fn,...)
 local yes,why=pcall(fn,...);if not yes then N.LastError=stage..': '..tostring(why)end
end
local function step()
 if _G.Aye641NewFeatures~=N then return end
 checked_NF('Графика',E.OptimizationTick)
 if S.FPSPingHUD and type(_G.Aye641TickFPSHUD)=='function' then checked_NF('FPSHUD',_G.Aye641TickFPSHUD) end
 if S.SmallCrosshair or S.PurpleCrosshair or S.PurpleVignette or S.PurpleAtmosphere or E._chAnyShown then
  checked_NF('Прицел',E.CrosshairTick)
 end
 if S.HitKillSounds or S.PurpleKillEffect or (N._hkState and N._hkState.fxActive) then
  checked_NF('ЗвукЭффект',E.HitKillTick)
 end
 if S.NoSmoke or S.NoRadiation or S.PurpleRadiation or S.PurpleAtmosphere or S.BlackSky or S.NoTrees or next(savedActors) then
  checked_NF('Окружение',N.SceneTick)
 end
 if S.NoRecoil then
  local ok,pawn=pcall(GD.GetPlayerCharacter)
  if not ok or not valid(pawn)then local got,value=call(E.PC(),'GetPlayerCharacterSafety');pawn=got and value end
  if valid(pawn)then checked_NF('Оружие',E.WeaponTick,pawn)else checked_NF('Восстановление',E.RestoreWeapons)end
 elseif next(originals) then
  checked_NF('Восстановление',E.RestoreWeapons)
 end
 local anyActive = S.Unlock165FPS or S.FPSPingHUD or S.BoostFPS or S.RemoveFog or S.NoSmoke or S.NoRadiation or S.PurpleRadiation or S.PurpleAtmosphere or S.PurpleCrosshair or S.PurpleVignette or S.HitKillSounds or S.PurpleKillEffect or S.BlackSky or S.NoGrass or S.NoTrees or S.SmallCrosshair or S.NoRecoil
 if not cachedTicker_NF then
  local okT, modT = pcall(require, 'common.time_ticker')
  if okT and modT then cachedTicker_NF = modT end
 end
 local interval = (N._hkState and N._hkState.fxActive) and .033 or (anyActive and .1 or .5)
 if cachedTicker_NF and cachedTicker_NF.AddTimerOnce then cachedTicker_NF.AddTimerOnce(interval,step)end
end
_G.__Aye641ResumeNewFeatures = function()
 nextFpsAssert = 0
 nextBoostAssert = 0
 nextSceneScan = 0
 sceneQueue = nil
 pcall(E.OptimizationTick)
 pcall(E.CrosshairTick)
 pcall(N.SceneTick)
 if S.FPSPingHUD and type(_G.Aye641TickFPSHUD) == 'function' then pcall(_G.Aye641TickFPSHUD) end
end
step()
-- SKINMODE Extras: Floating FPS HUD (UIContainers.Top), Purple Radiation, Collection Hall, Special Garage
local fpsSmooth, fpsDisplay, lastDrawnFps = 60.0, 60, -1
local cachedGS_FPSHUD = nil
_G.Aye641TickFPSHUD = function()
 local dt = nil
 if not cachedGS_FPSHUD then
  local okG, modG = pcall(import, 'GameplayStatics')
  if okG and modG then cachedGS_FPSHUD = modG end
 end
 local gs = cachedGS_FPSHUD
 local wWorld = slua and slua.getWorld and slua.getWorld()
 if gs and gs.GetWorldDeltaSeconds and wWorld then
  local okDt, valDt = pcall(gs.GetWorldDeltaSeconds, wWorld)
  if okDt then dt = tonumber(valDt) end
 end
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
  if fpsDisplay ~= lastDrawnFps then
   lastDrawnFps = fpsDisplay
   pcall(function()
    if UEnums and UEnums.ESlateVisibility then
     w:SetWidgetVisibility(UEnums.ESlateVisibility.HitTestInvisible)
    end
    w:SetText('@aye641 | FPS: ' .. tostring(fpsDisplay))
   end)
  end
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
   local acCls = import('ActorComponent') or (UClass and UClass.Load and UClass.Load('/Script/Engine.ActorComponent'))
   if actor.K2_GetComponentsByClass and acCls then comps = actor:K2_GetComponentsByClass(acCls)
   elseif actor.GetComponentsByClass and acCls then comps = actor:GetComponentsByClass(acCls) end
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
      c:SetColorParameter('SmokeColor', purple)
      c:SetColorParameter('GlowColor', purple)
     end
     if c.SetVariableLinearColor then
      c:SetVariableLinearColor('Color', purple)
      c:SetVariableLinearColor('TintColor', purple)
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

N.DonorWeaponTick=E.WeaponTick
N.RestoreWeapons=E.RestoreWeapons
N.OptimizationTick=E.OptimizationTick
N.Settings=S

end)()

;(function()
local A={Settings={AimEnabled=false,AimSpeed=100,AimFOV=30,ScopeFOVMult=1,AimDist=100,AimTarget=1,AimScopePred=1,AimVisCheck=true,AimIgKnock=true,AimIgBot=false,AimSniperScope=false,AimShotgun=false,MortarEnabled=false,KickControl=false,KickAmount=0,ManualAimTarget=1},Config={},State={CustomTextData={}}}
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

    angles.Pitch = angles.Pitch + (math.random() - 0.5) * 0.035
    angles.Yaw   = angles.Yaw   + (math.random() - 0.5) * 0.035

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
        local scanTTL=smoothIdle and 0.06 or 0.05
        if scanCache and scanCache.range==currentMaxDist
            and aimClock>=scanCache.time and (aimClock-scanCache.time)<scanTTL then
            enemies=scanCache.enemies
        else
            enemies=A.GetEnemyTargetsFromActors(currentMaxDist)
            if enemies and #enemies>0 then A.TargetCache={time=aimClock,enemies=enemies,range=currentMaxDist} end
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
        isADS = (_G.Aye641IsADS and _G.Aye641IsADS(player, pc, camManager)) or (isADS == true)
        local scopeMult = (isADS == true and tonumber(aimSettings.ScopeFOVMult)) or 1
        if scopeMult < 1 or scopeMult > 4 then scopeMult = 1 end
        local FOV_RADIUS = (fovVal / 100.0) * (viewportSize.X / 2.0) * scopeMult
        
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
                if slua.isValid(target.Mesh) and target.Mesh.MeshComponentUpdateFlag ~= 0 then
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
            
            -- Fast coarse FOV pre-check with lean margin (avoids tracing far off-FOV targets)
            if useVisCheck and type(target.K2_GetActorLocation) == "function" then
                local coarseLoc = target:K2_GetActorLocation()
                if coarseLoc then
                    coarseLoc.Z = coarseLoc.Z + 55.0
                    local cScr = FVector2D()
                    local cOk, cOut = pc:ProjectWorldLocationToScreen(coarseLoc, cScr, false)
                    if cOut then cScr = cOut end
                    if not cOk or cScr.X <= 0 or cScr.Y <= 0 then break end
                    local cdx, cdy = cScr.X - centerX, cScr.Y - centerY
                    if (cdx * cdx + cdy * cdy) > ((FOV_RADIUS * 1.45 + 140.0) ^ 2) then break end
                end
            end

            local tPos = nil
            if useVisCheck and _G.Aye641ResolveVisibleBone then
                local curTime = A.Now()
                local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
                A.VisibilityCache = A.VisibilityCache or {}
                local entry = A.VisibilityCache[tId]
                local visTTL = (entry and entry.hidden) and (isFiring and 0.10 or 0.14) or (isFiring and 0.08 or 0.06)
                if not entry or curTime < entry.time or (curTime - entry.time) > visTTL then
                    if not entry or (traceCountThisTick or 0) < 2 then
                        traceCountThisTick = (traceCountThisTick or 0) + 1
                        local visOk, visPt, visBone, visEdge = _G.Aye641ResolveVisibleBone(pc, player, camLoc, target, selBoneName, boneIdx, entry and entry.bone)
                        entry = { hidden = not visOk, pos = visPt, bone = visBone, isEdge = (visEdge == true), time = curTime }
                        A.VisibilityCache[tId] = entry
                    end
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
            
            if distScreen > FOV_RADIUS then
                local anyIn, anyDist = false, nil
                if _G.Aye641AnyBoneInFOV then
                    anyIn, anyDist = _G.Aye641AnyBoneInFOV(pc, target, centerX, centerY, FOV_RADIUS, FVector2D)
                end
                if not anyIn then break end
                distScreen = anyDist or distScreen
            end
            
            local currentScore = distScreen
            if prioMode == 1 and _G.Aye641ComputePriorityScore then
                local myAimPos = (_G.Aye641GetBonePos and _G.Aye641GetBonePos(player, "head", 1)) or camLoc
                currentScore = _G.Aye641ComputePriorityScore(target, myAimPos, distScreen)
            elseif prioMode == 2 then currentScore = player:GetDistanceTo(target)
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
        if _G.__AYE641_HUMANIZE_STEP then
            pitchStep,yawStep=_G.__AYE641_HUMANIZE_STEP(dPitch,dYaw,pitchStep,yawStep,now,isFiring)
        end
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
  local limits={AimSpeed={1,200},AimFOV={1,150},ScopeFOVMult={1,4},AimDist={1,500},AimTarget={1,3},AimScopePred={0,3},ManualAimTarget={1,3}}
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
  if type(ex.ESPExtras) == "table" then
   _G.g_vipserver_ESPOptions = _G.g_vipserver_ESPOptions or {}
   for _, k in ipairs({"Name", "Line", "Box", "Health", "Distance", "Skeleton", "GroinHighlight", "Counter", "ESPv2", "LootBox", "HideBots", "GrenadeWarning"}) do
    if ex.ESPExtras[k] ~= nil then _G.g_vipserver_ESPOptions[k] = (ex.ESPExtras[k] == true) end
   end
   if type(ex.ESPExtras.CounterOpacity) == "number" then
    _G.g_vipserver_ESPOptions.CounterOpacity = math.max(0, math.min(100, math.floor(ex.ESPExtras.CounterOpacity + 0.5)))
   end
   if type(ex.ESPExtras.CounterScale) == "number" then
    _G.g_vipserver_ESPOptions.CounterScale = math.max(40, math.min(150, math.floor(ex.ESPExtras.CounterScale + 0.5)))
   end
   if ex.ESPExtras.LuckyEgg ~= nil then _G.LUCKY_EGG_ESP_ON = (ex.ESPExtras.LuckyEgg == true) end
  end
  if type(ex.LunarFeatures) == "table" and _G.LunarFeatures and type(_G.LunarFeatures.Settings) == "table" then
   for k, v in pairs(ex.LunarFeatures) do
    if k ~= "AimEnabled" then _G.LunarFeatures.Settings[k] = v end
   end
   if type(_G.LunarFeatures.Wake) == "function" then pcall(_G.LunarFeatures.Wake) end
  end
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
 if not _G.ModMenuInitialized and type(_G.InitModMenuTab) == "function" then
  local okM, errM = pcall(_G.InitModMenuTab)
  if not okM and type(__Aye641Diag) == "function" then __Aye641Diag("menu_err", tostring(errM)) end
 end
 pcall(_G.__Aye641ShowCredits)
 safeMenuTries = safeMenuTries + 1
 if _G.ModMenuInitialized and bannerShown then return end
 if safeMenuTries >= 30 then return end
 local ok, t = pcall(require, 'common.time_ticker')
 if ok and t and t.AddTimerOnce then t.AddTimerOnce(2, ensureSafeMenu) end
end
local okMain, errMain = xpcall(Aye641PayloadMain, function(e) return debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e) end)
_G.Aye641PayloadDiagnostic = {ok = okMain, error = errMain}
if not okMain then
 if type(__Aye641Diag) == 'function' then __Aye641Diag('payload_main_err', tostring(errMain)) end
 error(tostring(errMain), 0)
end
ensureSafeMenu()
return true
]==========]
local function start()
 if _G.WHABypass and _G.WHABypass.Init then pcall(_G.WHABypass.Init) end
 if _G.InstallMissingBypasses then pcall(_G.InstallMissingBypasses)
            if _G.__Aye641PatchTss then pcall(_G.__Aye641PatchTss) end end
 resolveUE()
 refreshFactory(R.world,R.pc)
 local fn,why=load(source,'@aye641/match','t',env)
 if not fn then report('compile',why);R.phase='error';R.ready=false;return end
 local ok,err=pcall(fn)
 if not ok then report('initialize',err);R.phase='error';R.ready=false;return end
 R.loaded=true;R.phase='match';R.env=env;source=nil
 diag('start_ok','payload initialized')
end
local checkScheduledAt = 0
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
  if not R.loaded then diag('check','calling start()'); start() else diag('check','calling resume()'); R.phase='match'; resume() end
 end
 local ok,t=pcall(realRequire,'common.time_ticker')
 if ok and t and type(t.AddTimerOnce)=='function' then
  ticker=t
  checkScheduledAt = (os and os.clock and os.clock()) or 0
  t.AddTimerOnce(.25,check)
 else report('scheduler','common.time_ticker unavailable') end
end
parent.__AYE641_KICK_MATCH_CHECK = function()
 if R.stopped or parent[runtimeKey]~=R then return end
 if R.phase=='error' and not R.loaded then R.phase='waiting_match'; R.ready=false; R.stable=0; diag('kick','reset error phase') end
 local now = (os and os.clock and os.clock()) or 0
 if now - checkScheduledAt >= 1.5 or now < checkScheduledAt then
  diag('kick','resurrecting check()')
  check()
 end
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

    local function applyMeshHide(compObj, visible)
        if not compObj or not (slua and slua.isValid and slua.isValid(compObj)) then return end
        if type(compObj.SetVisibility) == "function" then pcall(compObj.SetVisibility, compObj, visible, true) end
        if type(compObj.SetHiddenInGame) == "function" then pcall(compObj.SetHiddenInGame, compObj, not visible, true) end
        if type(compObj.SetRenderInMainPass) == "function" then pcall(compObj.SetRenderInMainPass, compObj, visible) end
    end

    local function matchGearName(str, keywords)
        if type(str) ~= "string" or str == "" then return false end
        local low = str:lower()
        for _, kw in ipairs(keywords) do
            if low:find(kw, 1, true) then return true end
        end
        return false
    end

    local function setAttachedMeshesVis(player, comp, slotIds, keywords, visible)
        pcall(function()
            if comp and type(comp.GetMeshCompBySlot) == "function" then
                for _, sl in ipairs(slotIds) do
                    if sl ~= nil then
                        local okS, sm = pcall(comp.GetMeshCompBySlot, comp, sl)
                        if okS and sm then applyMeshHide(sm, visible) end
                    end
                end
                for sl = 0, 24 do
                    local okS, sm = pcall(comp.GetMeshCompBySlot, comp, sl)
                    if okS and sm and slua.isValid(sm) then
                        local nm = (type(sm.GetName) == "function" and sm:GetName()) or ""
                        local sk = tostring(sm.AttachSocketName or "")
                        local skMesh = (sm.SkeletalMesh and type(sm.SkeletalMesh.GetName) == "function" and sm.SkeletalMesh:GetName()) or ""
                        if matchGearName(nm, keywords) or matchGearName(sk, keywords) or matchGearName(skMesh, keywords) then
                            applyMeshHide(sm, visible)
                        end
                    end
                end
            end
            local mesh = player.Mesh
            if mesh and slua.isValid(mesh) and type(mesh.GetChildrenComponents) == "function" then
                local children = mesh:GetChildrenComponents(true)
                if children then
                    local n = type(children.Num) == "function" and children:Num() or #children
                    for i = 1, math.min(tonumber(n) or 0, 160) do
                        local c = children[i] or (type(children.Get) == "function" and children:Get(i - 1))
                        if c and slua.isValid(c) then
                            local sock = tostring(c.AttachSocketName or "")
                            local nm = (type(c.GetName) == "function" and c:GetName()) or ""
                            local skMesh = (c.SkeletalMesh and type(c.SkeletalMesh.GetName) == "function" and c.SkeletalMesh:GetName()) or ""
                            if matchGearName(sock, keywords) or matchGearName(nm, keywords) or matchGearName(skMesh, keywords) then
                                applyMeshHide(c, visible)
                            end
                        end
                    end
                end
            end
            if type(player.GetComponentsByClass) == "function" then
                for _, clsName in ipairs({"/Script/Engine.SkeletalMeshComponent", "/Script/Engine.StaticMeshComponent"}) do
                    local cls = UClass and UClass.Load and UClass.Load(clsName)
                    if cls then
                        local okC, comps = pcall(player.GetComponentsByClass, player, cls)
                        if okC and comps then
                            local cn = type(comps.Num) == "function" and comps:Num() or #comps
                            for ci = 1, math.min(tonumber(cn) or 0, 96) do
                                local c = comps[ci] or (type(comps.Get) == "function" and comps:Get(ci - 1))
                                if c and c ~= player.Mesh and slua.isValid(c) then
                                    local sock = tostring(c.AttachSocketName or "")
                                    local nm = (type(c.GetName) == "function" and c:GetName()) or ""
                                    local skMesh = (c.SkeletalMesh and type(c.SkeletalMesh.GetName) == "function" and c.SkeletalMesh:GetName()) or ""
                                    if matchGearName(sock, keywords) or matchGearName(nm, keywords) or matchGearName(skMesh, keywords) then
                                        applyMeshHide(c, visible)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if type(player.GetAttachedActors) == "function" then
                local okA, att = pcall(player.GetAttachedActors, player)
                if okA and att then
                    local cnt = type(att.Num) == "function" and att:Num() or #att
                    for ai = 1, math.min(tonumber(cnt) or 0, 32) do
                        local act = (type(att.Get) == "function" and att:Get(ai - 1)) or att[ai]
                        if act and slua.isValid(act) then
                            local anm = (type(act.GetName) == "function" and act:GetName()) or ""
                            if matchGearName(anm, keywords) and type(act.SetActorHiddenInGame) == "function" then
                                pcall(act.SetActorHiddenInGame, act, not visible)
                            end
                        end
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
            if (not okEnum or not EAvatarSlotType) and UEnums and UEnums.EAvatarSlotType then
                EAvatarSlotType = UEnums.EAvatarSlotType
            end
            local slotTbl = _G.CustSlotType or (_G.AddOutfit and _G.AddOutfit.CUST_SLOT)

            local helmetEnum = (EAvatarSlotType and (EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot or EAvatarSlotType.HelmetEquipemtSlot)) or (slotTbl and slotTbl.HelmetEquipemtSlot) or 9
            local bagEnum = (EAvatarSlotType and (EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot or EAvatarSlotType.BackpackEquipemtSlot)) or (slotTbl and slotTbl.BackpackEquipemtSlot) or 8
            local pendantEnum = (EAvatarSlotType and (EAvatarSlotType.EAvatarSlotType_BackPack_PendantSlot or EAvatarSlotType.BackPack_PendantSlot)) or (slotTbl and slotTbl.BackPack_PendantSlot) or 17
            local armorEnum = (EAvatarSlotType and (EAvatarSlotType.EAvatarSlotType_ArmorEquipemtSlot or EAvatarSlotType.ArmorEquipemtSlot)) or (slotTbl and slotTbl.ArmorEquipemtSlot) or 10

            local anySyncChanged = false
            if hideH then
                if comp and applySlotSyncHide(comp, helmetEnum, true) then anySyncChanged = true end
                setAttachedMeshesVis(player, comp, {helmetEnum}, {"helmet", "headgear", "cap", "helm"}, false)
                wasHidden.helmet = true
            elseif wasHidden.helmet then
                if comp and applySlotSyncHide(comp, helmetEnum, false) then anySyncChanged = true end
                setAttachedMeshesVis(player, comp, {helmetEnum}, {"helmet", "headgear", "cap", "helm"}, true)
                wasHidden.helmet = false
            end

            if hideB then
                if comp and applySlotSyncHide(comp, bagEnum, true) then anySyncChanged = true end
                if comp and applySlotSyncHide(comp, pendantEnum, true) then anySyncChanged = true end
                setAttachedMeshesVis(player, comp, {bagEnum, pendantEnum}, {"backpack", "bag", "pendant", "rucksack"}, false)
                wasHidden.backpack = true
            elseif wasHidden.backpack then
                if comp and applySlotSyncHide(comp, bagEnum, false) then anySyncChanged = true end
                if comp and applySlotSyncHide(comp, pendantEnum, false) then anySyncChanged = true end
                setAttachedMeshesVis(player, comp, {bagEnum, pendantEnum}, {"backpack", "bag", "pendant", "rucksack"}, true)
                wasHidden.backpack = false
            end

            if hideA then
                if comp and applySlotSyncHide(comp, armorEnum, true) then anySyncChanged = true end
                setAttachedMeshesVis(player, comp, {armorEnum}, {"armor", "vest", "bodyarmor", "kevlar", "chest"}, false)
                wasHidden.armor = true
            elseif wasHidden.armor then
                if comp and applySlotSyncHide(comp, armorEnum, false) then anySyncChanged = true end
                setAttachedMeshesVis(player, comp, {armorEnum}, {"armor", "vest", "bodyarmor", "kevlar", "chest"}, true)
                wasHidden.armor = false
            end

            pcall(function()
                if slua_GameFrontendHUD and type(slua_GameFrontendHUD.GetUserSettings) == "function" then
                    local us = slua_GameFrontendHUD:GetUserSettings()
                    if us and us.LocalHideHelmet ~= nil then us.LocalHideHelmet = hideH end
                end
            end)
            if comp then
                pcall(function()
                    if comp.bForceHideLocalHelmet ~= nil then comp.bForceHideLocalHelmet = hideH end
                    if comp.bForceHideLocalArmor ~= nil then comp.bForceHideLocalArmor = hideA end
                    if comp.bLocalSettingForceHide ~= nil then comp.bLocalSettingForceHide = (hideH or hideB or hideA) end
                    local okFHS, EForceHideState = pcall(import, "EForceHideState")
                    local okFHR, EForceHideStateReason = pcall(import, "EForceHideStateReason")
                    local stAll = (okFHS and EForceHideState and EForceHideState.All) or 1
                    local stNone = (okFHS and EForceHideState and EForceHideState.None) or 0
                    local rsn = (okFHR and EForceHideStateReason and (EForceHideStateReason.Client_InLocalSetting or EForceHideStateReason.Client_Prepared1)) or 0
                    for _, pair in ipairs({{helmetEnum, hideH}, {bagEnum, hideB}, {armorEnum, hideA}}) do
                        local sl, on = pair[1], pair[2]
                        if type(comp.SetForceHideStateData) == "function" then pcall(comp.SetForceHideStateData, comp, sl, on and stAll or stNone, rsn) end
                        if type(comp.SetForceHideState) == "function" then pcall(comp.SetForceHideState, comp, sl, on and stAll or stNone, rsn) end
                        if type(comp.SetAvatarVisibility) == "function" then pcall(comp.SetAvatarVisibility, comp, sl, not on) end
                        if type(comp.BP_SetAvatarVisibility) == "function" then pcall(comp.BP_SetAvatarVisibility, comp, sl, not on) end
                    end
                end)
            end
            if anySyncChanged and comp and type(comp.OnRep_BodySlotStateChanged) == "function" then
                pcall(comp.OnRep_BodySlotStateChanged, comp)
            end
        end)
    end

    local function gearLoop()
        if _G.__Aye641GearLoopToken ~= gearLoop then return end
        pcall(_G.Aye641GearHideTick)
        local cfg = _G.LexusConfig
        local anyOn = cfg and (cfg.HideHelmet == true or cfg.HideBackpack == true or cfg.HideArmor == true)
        if not _G.__Aye641GearTicker then
            local okT, t = pcall(require, "common.time_ticker")
            if okT and t then _G.__Aye641GearTicker = t end
        end
        local t = _G.__Aye641GearTicker
        if t and type(t.AddTimerOnce) == "function" then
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
