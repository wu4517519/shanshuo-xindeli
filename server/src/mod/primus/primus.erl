%%----------------------------------------------------
%% 最强仙尊——神殿玩法
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(primus).
-export([
    push_base/1
    ,push_list/1
    ,push_red_point/1
    ,sync_role/1
    ,combat/3
    ,combat_over/4
    ,apply_update/1
]).
-include("common.hrl").
-include("role.hrl").
-include("primus.hrl").
-include("var.hrl").
-include("combat.hrl").
-include("partner.hrl").
-include("dungeon.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc 基本信息
-spec push_base(#role{}) -> ok.
push_base(Role) ->
    CNum = var:get_var(Role, five, ?var_day_five_primus_cnum),
    CdTime = var:get_var(Role, other, ?var_other_primus_cd),
    sys_conn:pack_send(20700, {CNum, CdTime}),
    ok.

%% @doc 推送列表信息
-spec push_list(#role{}) -> ok.
push_list(_Role) ->
    L = ets:tab2list(primus),
    CliL = [to_cli(I) || I <- L],
    sys_conn:pack_send(20701, {CliL}),
    ok.
to_cli(#primus{pos = Pos, num = Num, status = Status, look_id = LookId, role_id = {Rid,SrvId}, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile}) ->
    #{unit_id := UnitId} = primus_data:get_unit({Pos, Num}),
    {Pos, Num, Status, LookId, Rid, SrvId, Name, Lev, FaceId, UnitId, FaceUpdateTime, FaceFile}.

%% 红点
-spec push_red_point(#role{}) -> ok.
push_red_point(Role) ->
    IsShow = var:get_list_val(Role, day, ?var_day_first_login_red_point, primus, 1),
    IsOnPos = primus_mgr:is_on_pos(Role#role.id),
    PushStatue = util:if_true(IsShow == ?true andalso not IsOnPos, ?true, ?false),
    sys_conn:pack_send(20706, {PushStatue}),
    ok.

%% @doc 同步角色信息
-spec sync_role(#role{}) -> ok.
sync_role(Role = #role{lev = Lev, id = RoleId, name = Name, power = Power, face_id = FaceId}) -> 
    MaxDunId = dungeon:max_dun_id(Role),
    case Lev >= primus_data:get_const(open_lev) andalso MaxDunId >= primus_data:get_const(open_dun_id) of
        true ->
            case ets:match(primus, #primus{role_id = RoleId, pos = '$1', _='_'}) of 
                [[Pos]] -> 
                    LookId = role_looks:look_used(Role),
                    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                    primus_mgr:async_exec(?MODULE, apply_update, [{update_role, #primus{pos = Pos, role_id = RoleId, name = Name, lev = Lev, power = Power, look_id = LookId, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile}}]),
                    ok;
                _ -> ok 
            end;
        _ -> ok 
    end.

%% @doc 战斗处理
-spec combat(#role{}, Pos::pos_integer(), Num::pos_integer()) -> {ok, #role{}} | {false, binary()}.
combat(Role = #role{id = RoleId, lev = Lev}, Pos, Num) when Num =:= 1 orelse Num =:= 5 orelse Num =:= 10 ->
    MaxDunId = dungeon:max_dun_id(Role),
    NeedLev = primus_data:get_const(open_lev),
    NeedDunId = primus_data:get_const(open_dun_id),
    case primus_data:get(Pos) of
        _ when NeedLev > Lev ->
            {false, util:fbin(?T("主角达~w级后开启"), [NeedLev])};
        _ when NeedDunId > MaxDunId ->
            #dungeon_data{name = DName} = dungeon_data:get(NeedDunId),
            {false, util:fbin(?T("通关~ts关后开启"), [DName])};
        #{arena_rank := NeedArenaRank} ->
            Now = date:unixtime(),
            CdTime = var:get_var(Role, other, ?var_other_primus_cd),
            DayNum = var:get_var(Role, five, ?var_day_five_primus_cnum),
            DayMax = primus_data:get_const(daily_challenge_limit),
            MaxNum = primus_data:get_const(evolution_limit),
            ArenaRank = arena_lib:role_rank(RoleId),
            case primus_mgr:lookup(Pos) of 
                _ when CdTime > Now ->
                    {false, util:fbin(?T("~ts后可挑战"), [format:sec(CdTime - Now)])};
                _ when DayNum >= DayMax ->
                    {false, ?T("今天挑战次数已达上限")};
                _ when NeedArenaRank > 0 andalso (NeedArenaRank < ArenaRank orelse ArenaRank =:= 0) ->
                    {false, util:fbin(?T("需要竞技场排名达~w名"), [NeedArenaRank])};
                {ok, #primus{role_id = RoleId}} ->
                    {false, ?T("当前已占领该位置")};
                {ok, #primus{num = NowNum}} ->
                    NextNum = min(MaxNum, NowNum + Num),
                    case primus_data:get_unit({Pos, NextNum}) of 
                        Data = #{unit_id := UnitId, attr := DAttr, min := Min} ->
                            Lock = {primus, Pos},
                            case sys_env:lock_pid(Lock) of
                                true ->
                                    AddLev = case Data of 
                                        #{lev := [{X, Y}]} -> round((NextNum - Min) * Y / X);
                                        _ -> 0
                                    end,
                                    DefAttrs = [{AttrName, math:pow((1000 + AttrVal) / 1000, NextNum - Min) * 1000 - 1000} || {AttrName, AttrVal} <- DAttr],
                                    DefAttrFun = fun(FO = #fight_object{lev = Lev1}) ->
                                         combat_lib:add_base_attr(FO#fight_object{lev = Lev1 + AddLev}, DefAttrs)
                                    end,
                                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{Pos, NowNum, NextNum}]}, def_add_attr => DefAttrFun},
                                    case catch combat_lib:start_mon_combat(Role, ?COMBAT_TYPE_PRIMUS, UnitId, Args) of
                                        {false, Reason} -> 
                                            sys_env:unlock(Lock),
                                            {false, Reason};
                                        {ok, ComPid} ->
                                            ets:insert(game_lock, {Lock, ComPid}),
                                            NRole = role_trigger:fire(#evt_primus_fight{}, Role),
                                            {ok, NRole};
                                        _Err ->
                                            ?ERR("角色[~ts]对位置[~w:~w]发起战斗失败:~w", [Role#role.name, Pos, NextNum, _Err]),
                                            sys_env:unlock(Lock),
                                            {false, ?T("发起战斗失败")}
                                    end;
                                _ ->
                                    {false, ?T("该位置正在被攻击")}
                            end; 
                        _ ->
                            {false, ?T("单位数据不存在")}
                    end;
                _  ->
                    {false, ?T("位置信息不存在")}
            end;
        _ ->
            {false, ?T("位置配置信息不存在")}
    end;
combat(_Role, _Pos, _Num) ->
    {false, ?T("次数参数信息不对")}.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId},
    #combat_result{result = ?COMBAT_RESULT_WIN, replay_id = ReplayId, a_stat_info = AStatInfo, hurt_statistics = HurtStatistics},
    #combat{formation = Formation, attack_list = AttackList, target_role_name = TargetName}, {Pos, NowNum, NextNum}) ->
    #{name := PName} = primus_data:get(Pos),
    NoticeMsg = 
    case primus_mgr:lookup(Pos) of 
        {ok, #primus{role_id = OldRoleId, name = OldName}} when OldRoleId =/= {0, <<>>} ->
            color:msg(?T("新的强者诞生！玩家~ts在星河神殿中成功挑战“~ts”占有者~ts，成为新的占有者！将接受神位带来的巨大战力加成！~ts~ts"), [Role, {green, PName}, {name, OldRoleId, OldName}, {href,{?click_type_combat_replay,blue,[ReplayId], ?T("【查看录像】")}}, {href, {?click_type_primus, green, [], ?T("【我要挑战】")}}]);
        _ ->
            color:msg(?T("大新闻！玩家~ts在星河神殿中成功挑战“~ts”，成为第一位占有者！将接受神位带来的巨大战力加成！~ts~ts"), [Role, {green, PName}, {href,{?click_type_combat_replay,blue,[ReplayId], ?T("【查看录像】")}}, {href, {?click_type_primus, green, [], ?T("【我要挑战】")}}])
    end,
    notice:broadcast(rumor_left_top, NoticeMsg),
    {_, FormationType, FormationLev} = list_util:keyfind(?COMBAT_GROUP_A, 1, Formation, {1, 1, 1}),
    LookId = role_looks:look_used(Role),
    Role1 = var:acc_var(Role, five, ?var_day_five_primus_cnum),
    NRole = role_trigger:fire([#r_evt_primus_first_fight_rank{rank = Pos}, #r_evt_primus_first_fight_pass{rank = Pos}], Role1),
    combat_end:send_combat_end_with_no_window(Role, ?COMBAT_TYPE_PRIMUS),
    sys_env:unlock({primus, Pos}),
    Time = date:unixtime(),
    PList = calc_partner_info(AStatInfo, [FO || FO = #fight_object{object_type = ?FIGHT_TYPE_PARTNER} <- AttackList], []),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    Log = #primus_log{role_id = RoleId, name = Name, lev = Lev, face_id = FaceId, power = Power, replay_id = ReplayId, time = Time, num = max(0, NextNum - NowNum), formation_type = FormationType, formation_lev = FormationLev, partner_list = PList, face_update_time = FaceUpdateTime, face_file = FaceFile},
    primus_mgr:async_exec(?MODULE, apply_update, [{update, #primus{pos = Pos, num = NextNum, role_id = RoleId, name = Name, lev = Lev, power = Power, look_id = LookId, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile}, Log}]),
    push_base(NRole),
    notice:alert(?T("战斗胜利")),
    sys_conn:pack_send(20705, {Pos, NowNum, NextNum, TargetName, HurtStatistics}),
    log:save(join, {NRole, ?LS("功能玩法"), ?LS("星河神殿")}),
    {ok, NRole, #{is_show_panel => 2}};
combat_over(Role, _CombatResult, _Combat, {Pos, _NowNum, _NextNum}) ->
    sys_env:unlock({primus, Pos}),
    Role1 = var:acc_var(Role, five, ?var_day_five_primus_cnum),
    NRole = var:set_var(Role1, other, ?var_other_primus_cd, date:unixtime() + primus_data:get_const(lose_challange_cd)),
    push_base(NRole),
    log:save(join, {NRole, ?LS("功能玩法"), ?LS("星河神殿")}),
    {ok, NRole, #{is_show_panel => 1}};
combat_over(_Role, _CombatResult, _Combat, _Args) ->
    ?ERR("~ts=战斗结果匹配不到处理方案===>~w", [_Role#role.name, _Args]),
    ok.
calc_partner_info([], _AttackList, L) ->
    L;
calc_partner_info([#{pos := Pos, object_id := Id, object_bid := Bid, hp := Hp, hp_max := HpMax, hurt := Hurt, curt := Curt, be_hurt := BeHurt} | T], AttackList, L) ->
    case lists:keyfind(Id, #fight_object.object_id, AttackList) of
        #fight_object{lev = Lev, star = Star} ->
            P = #{pos => Pos, id => Id, bid => Bid, lev => Lev, star => Star, hp => Hp, hp_max => HpMax, hurt => Hurt, curt => Curt, be_hurt => BeHurt},
            calc_partner_info(T, AttackList, [P | L]);
        _ ->
            calc_partner_info(T, AttackList, L)
    end.

%% @doc 数据更新处理
-spec apply_update(tuple()) -> ok.
apply_update({update, #primus{pos = Pos, num = NextNum, role_id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, look_id = LookId}, Log}) ->
    case ets:match_object(primus, #primus{role_id = RoleId, _='_'}) of 
        [P1 = #primus{pos = Pos1}] -> 
            #{look_id := LookId1} = primus_data:get(Pos1),
            honor_mgr:clear({primus, Pos1}),
            d_ets_lib:save_d_ets(primus, P1#primus{role_id = {0,<<>>}, name = <<>>, lev = 0, face_id = 0, look_id = LookId1});
        _ -> pass 
    end,
    #{honor_id := HonorId} = primus_data:get(Pos),
    honor_mgr:replace({primus, Pos}, [{RoleId, HonorId}], 0),
    {ok, P} = primus_mgr:lookup(Pos),
    NewP = P#primus{num = NextNum, role_id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile},
    d_ets_lib:save_d_ets(primus, NewP),
    combat_replay_mgr:acc_replay_reference(Log#primus_log.replay_id),
    Logs = primus_mgr:get_logs(Pos),
    {NewLogs, DelLogs} = list_util:split(3, [Log | Logs]),
    [combat_replay_mgr:dec_replay_reference(ReplayId) || #primus_log{replay_id = ReplayId} <- DelLogs],
    d_ets_lib:save_ets(primus_log, {Pos, NewLogs}),
    role_lib:cast(by_id, RoleId, {?MODULE, push_list, []});
apply_update({update_role, #primus{pos = Pos, role_id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, look_id = LookId}}) ->
    case primus_mgr:lookup(Pos) of 
        {ok, P = #primus{role_id = RoleId}} ->
            NewP = P#primus{role_id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile},
            d_ets_lib:save_d_ets(primus, NewP),
            role_lib:cast(by_id, RoleId, {?MODULE, push_list, []});
        _ -> pass 
    end.
