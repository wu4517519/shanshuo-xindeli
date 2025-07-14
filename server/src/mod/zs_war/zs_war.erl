%%----------------------------------------------------
%% 众神战场逻辑处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(zs_war).
-export([
     sign/1
     ,sync_ui_status/1
     ,sync_formation/1
     ,set_formation/2
     ,use_skill/2
     ,apply_use_skill/2
     ,reward/3
     ,apply_reward/2
     ,combat/3
     ,combat_over/2
]).
-include("common.hrl").
-include("role.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("zs_war.hrl").
-include("combat.hrl").
-include("assets.hrl").
-include("game_assets.hrl").
-include("log.hrl").
-include("gain.hrl").

%% @doc 报名处理
-spec sign(#role{}) -> {ok, #role{}} | {false, binary()}.
sign(Role = #role{lev = Lev}) ->
    MinLev = zs_war_data:get_const(limit_lev),
    case Lev < MinLev of
        true ->
            {false, util:fbin(?T("等级不足, ~w级开启"), [MinLev])};
        _ ->
            {ok, ZsWarRole} = role_convert:do(zs_war_role, Role),
            SysFormation = #formation_sys{type = FormationType, pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER), 
            NewZsWarRole = ZsWarRole#zs_war_role{pos_info = PosInfo, formation_type = FormationType},
            zs_war_mgr:info({sign, NewZsWarRole}),
            {ok, NRole} = formation:save_sys_formation(Role, SysFormation#formation_sys{id = ?FORMATION_SYS_TYPE_ZS_WAR}),
            log:save(join, {NRole, ?LS("功能玩法"), ?LS("众神战")}),
            {ok, NRole}
    end.

%% @doc 同步UI奖励
-spec sync_ui_status(#role{}) -> #role{}.
sync_ui_status(_Role = #role{id = RoleId, pid = RolePid, ui_combat_type = UICombatType}) ->
    UI = util:if_true(UICombatType =:= ?COMBAT_TYPE_ZS_WAR, ?true, ?false),
    zs_war_zone:info(RoleId, {sync_ui_status, RoleId, RolePid, UI}),
    ok.

%% @doc 阵法信息.
-spec sync_formation(#role{}) -> ok.
sync_formation(Role = #role{id = RoleId}) ->
    #formation_sys{type = FormationType, pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ZS_WAR), 
    zs_war_zone:info(RoleId, {sync_formation, RoleId, FormationType, PosInfo}),
    ok.

%% @doc 设置阵法
-spec set_formation(#role{}, #formation_sys{}) -> {false, binary()} | {ok, #role{}}.
set_formation(Role = #role{id = RoleId}, FormationSys = #formation_sys{type = FormationType, pos_info = PosInfo}) ->
    {ok, NRole} = formation:save_sys_formation(Role, FormationSys),
    zs_war_zone:info(RoleId, {sync_formation, RoleId, FormationType, PosInfo}),
    {ok, NRole}.

%% @doc 使用技能
-spec use_skill(#role{}, non_neg_integer()) -> ok | {false, bitstring()}.
use_skill(#role{id = RoleId, assets = #assets{gold = Gold, red_gold = RedGold, coin = Coin}}, Id) ->
    case zs_war_data:get_skill(Id) of
        #zs_war_skill_data{} ->
            case zs_war_zone:info(RoleId, {use_skill, RoleId, Id, #{gold=>Gold, red_gold=>RedGold,coin=>Coin}}) of 
                not_pid ->
                    {false, ?T("当前不在众神战场中")};
                _ ->
                    ok
            end;
        _ ->
            {false, ?T("不存在技能数据")}
    end;
use_skill(_Role, _Id) ->
    {false, ?T("不在众神战状态中")}.

%% @doc 回调扣钻石 非严格版本 暂时先这样处理
-spec apply_use_skill(#role{}, Id::non_neg_integer()) -> ok | {false, bitstring()}.
apply_use_skill(Role, Id) ->
    #zs_war_skill_data{loss = Loss} = zs_war_data:get_skill(Id),
    GL = format:val_to_loss(Loss, zs_war_use_skill),
    case role_gain:do(Role, GL) of
        {false, _} ->
            ?ERR("玩家[~ts]使用技能:~w消耗失败", [Role#role.name, Id]),
            ok;
        {ok, NRole} ->
            log:log_gain(GL, Role, NRole, ?log_zs_war_use_skill, util:fbin("使用技能:~w", [Id])),
            {ok, NRole}
    end.

%% @doc 奖励领取
-spec reward(#role{}, Type::pos_integer(), Num::pos_integer()) -> ok | {false, binary()}.
reward(#role{id = RoleId, pid = RolePid}, Type, Num) ->
    case zs_war_zone:info(RoleId, {reward, RoleId, RolePid, Type, Num}) of 
        not_pid ->
            {false, ?T("当前不在众神战场中")};
        _ ->
            ok
    end.

%% @doc 奖励回调
-spec apply_reward(#role{}, #{}) -> ok | {ok, #role{}}.
apply_reward(Role = #role{ui_combat_type = UICombatType}, #{type := Type, add_score := AddScore, items:=L = [_ | _]}) ->
    GL = format:val_to_gain(L, zs_war_reward),
    case role_gain:do(Role, GL) of
        {false, _} ->
            ok;
        {ok, NRole} ->
            case UICombatType of 
                ?COMBAT_TYPE_ZS_WAR ->
                    Msg0 = format:gain_text(GL, #gain_loss_opts{type = ?gain_notice_text}, Role),
                    Msg = case {Type, AddScore} of 
                         {_, 0} -> util:fbin(?T("~ts（超过~w场战斗只获银币奖励）"), [Msg0, zs_war_data:get_const(reward_times)]);
                         {_, _} -> util:fbin(?T("~ts，荣誉积分+~w"), [Msg0, AddScore])
                    end,
                    notice:alert(Role, Msg);
                _ -> pass 
            end,
            log:log_gain(GL, Role, NRole, ?log_zs_war_reward, util:fbin("奖励", [])),
            {ok, NRole}
    end;
apply_reward(Role, Data = #{group := Group, type := Type, num := Num}) ->
    BaseItems = maps:get(items, Data, []),
    DropIds = maps:get(drop_ids, Data, []),
    {DropItems, _NoticeItems, _NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    AllItems = item_lib:merge(DropItems, BaseItems),
    GL = format:val_to_gain(AllItems, zs_war),
    case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of
        {ok, NRole} ->
            log:log_gain(GL, Role, NRole, ?log_zs_war_num, util:fbin("次数奖励领取group=~w,type=~w,num=~w", [Group,Type,Num])),
            sys_conn:pack_send(21427, {?true, <<>>, Type, Num}),
            {ok, NRole};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
            ok
    end;
apply_reward(_Role, _) ->
    ok.

%% @doc 发起战斗
-spec combat(#zs_war_role{}, #zs_war_role{}, #{}) -> ok.
combat(R1 = #zs_war_role{is_robot = ?true}, R2, Ext) ->
    combat(R2, R1, Ext);
combat(R1 = #zs_war_role{id = RoleId1, name = Name1, zone_pid = ZonePid, partner_hp = PartnerHp1}, R2 = #zs_war_role{id = RoleId2, name = Name2, partner_hp = PartnerHp2, camp = Camp2}, Ext) ->
    {AFormationType, AFormationLev, AtkList, ACRoles} = gen_fight_objects(R1, ?COMBAT_GROUP_A, Ext),
    {BFormationType, BFormationLev, DefList, BCRoles} = gen_fight_objects(R2, ?COMBAT_GROUP_B, Ext),
    CombatRoles = ACRoles ++ BCRoles,
    TargetName = util:fbin("[~ts]~ts", [zs_war_zone:camp_name(Camp2), Name2]),
    Args = #{terminate_func => {?MODULE, combat_over, [{ZonePid, RoleId1, RoleId2}]}, on_role_combat_end => {?MODULE, combat_over, [{ZonePid, RoleId1, RoleId2}]}, target_role_name => TargetName, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], ext_args => []},
    case combat_lib:start_pk(?COMBAT_TYPE_ZS_WAR, AtkList, DefList, CombatRoles, Args) of
        {ok, _ComPid} ->
            ok;
        _Err ->
            zs_war_zone:info(ZonePid, {combat_cancel, RoleId1}),
            zs_war_zone:info(ZonePid, {combat_cancel, RoleId2}),
            ?ERR("~w:~ts pk ~w:~ts=start_combat_err===>~w hp1=~w hp2=~w", [RoleId1, Name1, RoleId2, Name2, _Err, PartnerHp1, PartnerHp2])
    end.

%% @doc 获取属性加成
get_buff_attr(#zs_war_role{id = RoleId, group = Group, camp = Camp, win = Win, lose = Lose}, Ext) ->
    #zs_war_guard_data{role_attr = Attr1, camp_attr = Attr2} = zs_war_data:get_guard({Group, Camp}),
    Now = date:unixtime(),
    CampAttr = 
    case maps:get(Camp, Ext, undefined) of 
        #{role_id := RoleId, buff_end_time := EndTime} when Now > EndTime -> Attr1;
        #{role_id := RoleId2, buff_end_time := EndTime} when RoleId2 =/= null andalso EndTime > Now -> Attr2;
        _ -> []
    end,
    CampAttr ++ zs_war_data:buff_attr({Group,1,Win}) ++ zs_war_data:buff_attr({Group, 2, Lose}).

%% @doc 获取战斗信息
gen_fight_objects(R = #zs_war_role{id = RoleId, robot_id = RobotId, lev = Lev, power = Power, partner_hp = HpList, formation_type = FormationType}, _CGroup, Ext) when RobotId > 0 ->
    BuffAttr = get_buff_attr(R, Ext),
    Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
    Role = Role0#role{lev = Lev},
    FL0 = robot:gen_fight_objects(Role, RobotId, #{power => Power div 5}, RoleId),
    FL1 = [combat_lib:add_base_attr(FO, BuffAttr) || FO <- FL0],
    FL = combat_lib:init_fight_object_hp(FL1, HpList),
    FormationLev = 1,
    {FormationType, FormationLev, FL, []};
gen_fight_objects(R = #zs_war_role{id = RoleId, pid = Pid, name = Name, lev = Lev, pos_info = PosInfo, face = FaceId, gid = Gid, gname = Gname, formation_type = FormationType, camp = Camp}, CGroup, Ext) ->
    case role_robot:get_role(RoleId) of 
        {ok, Robot} ->
            TargetName = util:fbin("[~ts]~ts", [zs_war_zone:camp_name(Camp), Name]),
            CR = case util:is_process_alive(Pid) of 
                true -> #combat_role{id = RoleId, pid = Pid, conn_pid = 0, group = CGroup, is_auto = true, name = TargetName, lev = Lev, is_offline = true, face_id = FaceId, gid = Gid, gname = Gname, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false};
                _ -> #combat_role{id = RoleId, pid = robot, conn_pid = 0, group = CGroup, is_auto = true, name = TargetName, lev = Lev, is_offline = true, face_id = FaceId, gid = Gid, gname = Gname, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false}
            end,
            FormationLev = formation_lib:get_formation_lev(Robot, FormationType),
            {FormationType, FormationLev, gen_fight_objects_(PosInfo, R, Robot, Ext, []), [CR]};
        _ ->
            ?ERR("获取角色[~w][~ts]机器人数据失败", [RoleId, Name]),
            {1, 1, [], []}
    end.
gen_fight_objects_([], ZsRole, Robot = #role_robot{name = Name, partners = [#partner{id = Id} | _]}, Ext, []) ->
    ?ERR("角色[~ts]阵上伙伴已分解，随便取一个使用", [Name]),
    gen_fight_objects_([#formation_pos{id = Id, pos = 1}], ZsRole, Robot, Ext, []);
gen_fight_objects_([], #zs_war_role{partner_hp = HpList}, _Robot, _Ext, L) ->
    combat_lib:init_fight_object_hp(L, HpList);
gen_fight_objects_([#formation_pos{id = PId, pos = Pos} | T], R = #zs_war_role{id = RoleId, formation_type = FormationType}, Robot = #role_robot{partners = Partners}, Ext, L) ->
    case lists:keyfind(PId, #partner.id, Partners) of  
        false ->
            gen_fight_objects_(T, R, Robot, Ext, L);
        P ->
            #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
            Pos1 = list_util:keyfind(Pos, FightPos),
            FO1 = partner_lib:gen_fight_object(RoleId, 0, P, combat_lib:is_leader(Pos), RoleId, ?true),
            BuffAttr = get_buff_attr(R, Ext),
            FO2 = combat_lib:add_base_attr(FO1#fight_object{pos = Pos1}, BuffAttr),
            gen_fight_objects_(T, R, Robot, Ext, [FO2 | L]) 
    end.

%% @doc 战斗结束处理
-spec combat_over(#combat{} | #combat_result{}, tuple()) -> ok.
combat_over(#combat{combat_roles = Roles}, {ZonePid, RoleId1, RoleId2}) ->
    [role:apply(async, RolePid, {fun(R) -> 
         combat_end:send_combat_end_with_no_window(R, ?COMBAT_TYPE_ZS_WAR),
         ok
    end}) || #combat_role{watching = ?true, pid = RolePid} <- Roles, is_pid(RolePid)],
    case get(zs_war_combat_over) of
        undefined ->
            ?ERR("战斗异常结束"),
            zs_war_zone:info(ZonePid, {combat_cancel, RoleId1}),
            zs_war_zone:info(ZonePid, {combat_cancel, RoleId2});
        _ -> pass
    end;
combat_over(CombatResult = #combat_result{}, {ZonePid, RoleId1, RoleId2}) ->
    put(zs_war_combat_over, true),
    zs_war_zone:info(ZonePid, {combat_over, RoleId1, RoleId2, CombatResult}).
