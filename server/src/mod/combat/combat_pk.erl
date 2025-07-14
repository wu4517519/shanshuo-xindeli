%%----------------------------------------------------
% 战斗pk处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(combat_pk).
-export([
    pk_target/4
    ,agree_pk_target/3
    ,apply_agree_pk_target/2
    ,combat_over/4
    ,share/2
    ,gm_must_pk/2
    ,combat_over_gm_must/4
]).
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("combat_replay.hrl").
-include("formation.hrl").
-include("say.hrl").
-include("guild.hrl").
-include("replay_hall.hrl").

%% @doc 玩家pk处理
-spec pk_target(#role{}, binary() | role_id(), 0..1, 0..1) -> {false, binary()} | {ok, #role{}}.
pk_target(Role, TarName, Mode, IsProvince) when is_binary(TarName) ->
    case db:get_row("select rid, srv_id from role where name = ? or account = ? limit 1", [TarName, TarName]) of 
        {ok, [Rid, SrvId]} -> pk_target(Role, {Rid, SrvId}, Mode, IsProvince);
        _ -> {false, ?T("玩家不存在")}
    end;
pk_target(#role{id = RoleId}, RoleId, _, _) ->
    {false, ?T("不能与自己PK")};
pk_target(#role{lev = Lev}, _RoleId, _, _) when Lev < 20 ->
    {false, ?T("20级以后才能切磋")};
pk_target(Role, TarRoleId, ?false, IsProvince) ->
    {ok, R = #role_robot{name = TargetName, gname = GName, lev = TarLev, face_id = TarFace, face_update_time = FaceUpdateTime, face_file = FaceFile, m_formation = #m_formation{use_lineup= Id, all_lineups = AllLine, list = List}}} = role_robot:get_role(TarRoleId),
    {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
    AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
    AttackList2 = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
    AttackList = combat_attr:calc(AttackList2, ?COMBAT_TYPE_PK, Role),
    #formation_lineup{pos_info = PosInfo, type = BFormationType, hallows_id = HallowsId} = lists:keyfind(Id, #formation_lineup.id, AllLine),
    {_, BFormationLev, _} = list_util:keyfind(BFormationType, 1, List, {1, 1, 0}),
    BFightPos = formation_lib:gen_fight_pos(PosInfo, BFormationType),
    ?DEBUG("PK LINE:~w===>~w hallows_id=~w", [{Id, AllLine}, BFightPos, HallowsId]),
    {ok, DefList0} = role_robot:to_fight_objects(R, [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0]),
    DefList1 = sprite_tree:gen_fight_object(R) ++ hallows_lib:gen_fight_object(R, HallowsId) ++ DefList0,
    DefList = combat_attr:calc(DefList1, ?COMBAT_TYPE_PK, R),
    ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{power => Role#role.power, formation_type => AFormationType, rank => arena_lib:role_rank(Role#role.id)}),
    ReplayInfo = replay_hall:convert(ReplayInfo0, b, R, #{power => R#role_robot.power, formation_type=>BFormationType, rank => arena_lib:role_rank(TarRoleId)}),
    Args = #{on_role_combat_end => {?MODULE, combat_over, [{TarRoleId, TargetName, GName, TarLev, TarFace, IsProvince, FaceUpdateTime, FaceFile}]}, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => TargetName, replay_info => ReplayInfo},
    combat_lib:start_combat(Role, ?COMBAT_TYPE_PK, AttackList, [DefList], Args),
    {ok, Role};
pk_target(Role, TarRoleId, ?true, IsProvince) ->
    {AFormationType, AFormationLev, AFightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
    AttackList1 = combat_lib:gen_fight_objects(Role, AFightPos),
    AttackList2 = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
    AttackList = combat_attr:calc(AttackList2, ?COMBAT_TYPE_PK, Role),
    {ok, TargetName, TarGName, TarLev, TarFace, BFormationType, BFormationLev, DefList, BCombatRole, BReplayInfo, FaceUpdateTime, FaceFile} = role_lib:call(by_id, TarRoleId, {fun(R = #role{guild_bag = #guild_bag{name = GName1}, lev = TarLev1, face_id = TarFace1}) ->
        {FormationType, FormationLev, BFightPos, BFormationArgs} = formation_lib:combat_formation_info(R),
        FOList1 = combat_lib:gen_fight_objects(R, BFightPos),
        FOList2 = sprite_tree:gen_fight_object(R) ++ hallows_lib:gen_fight_object(R, maps:get(hallows_id, BFormationArgs, 0)) ++ FOList1,
        FOList = combat_attr:calc(FOList2, ?COMBAT_TYPE_PK, R),
        ReplayInfo0 = replay_hall:convert(#replay_info{}, b, R, #{power => R#role.power, formation_type => FormationType, rank => arena_lib:role_rank(TarRoleId)}),
        {ok, CombatRole} = role_convert:do(combat_role, R),
        {_, FaceFile1, FaceUpdateTime1} = role_face:face_info(R),
        {ok, {ok, R#role.name, GName1, TarLev1, TarFace1, FormationType, FormationLev, FOList, CombatRole, ReplayInfo0, FaceUpdateTime1, FaceFile1}}
    end}),
    {ok, ACombatRole} = role_convert:do(combat_role, Role),
    ReplayInfo = replay_hall:convert(BReplayInfo, a, Role, #{power => Role#role.power, formation_type => AFormationType, rank => arena_lib:role_rank(Role#role.id)}),
    Args = #{on_role_combat_end => {?MODULE, combat_over, [{TarRoleId, TargetName, TarGName, TarLev, TarFace, IsProvince, FaceUpdateTime, FaceFile}]}, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => TargetName, replay_info => ReplayInfo},
    combat_lib:start_pk(?COMBAT_TYPE_PK, AttackList, DefList, [ACombatRole, BCombatRole], Args),
    {ok, Role};
pk_target(Role = #role{id = RoleId =  {Rid, SrvId}, name = Name, lev = Lev, face_id = FaceId}, TarRoleId, 2, IsProvince) ->
    case role_robot:get_role(TarRoleId) of 
        {ok, #role_robot{auto_pk = ?false, name = TargetName}} -> %% 需要对方同意才能切磋
            Now = date:unixtime(),
            Timeout = combat_type_data:get_const(pk_req_timeout),
            case lists:keyfind(TarRoleId, 1, util:get(combat_pk_list, [])) of 
                {_, #{time := Time}} when Now - Time < Timeout ->
                    {false, util:fbin(?T("~ts钟后才能再次发出切磋请求哦"), [format:sec(Timeout + Time - Now)])};
                _ ->
                    case role_query:pid(by_id, TarRoleId) of 
                        {ok, TarPid} ->
                            notice_below:send_challenge({role_pid, TarPid}, {Rid, SrvId, Name, Lev, FaceId}),
                            put(combat_pk_list, lists:keystore(TarRoleId, 1, util:get(combat_pk_list, []), {TarRoleId, #{time => Now, agree => 0, is_province => IsProvince}})),
                            notice:alert(util:fbin(?T("向玩家~ts发送了切磋请求，请耐心等待回复！"), [TargetName])),
                            {ok, Role};
                        _ ->
                            {false, ?T("对方不在线")}
                    end 
            end;
        {ok, R = #role_robot{name = TargetName, gname = GName, lev = TarLev, face_id = TarFace, face_update_time = FaceUpdateTime, face_file = FaceFile, m_formation = #m_formation{use_lineup= Id, all_lineups = AllLine, list = List}}} ->
            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
            AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
            AttackList2 = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
            AttackList = combat_attr:calc(AttackList2, ?COMBAT_TYPE_PK, Role),
            #formation_lineup{pos_info = PosInfo, type = BFormationType, hallows_id = HallowsId} = lists:keyfind(Id, #formation_lineup.id, AllLine),
            {_, BFormationLev, _} = list_util:keyfind(BFormationType, 1, List, {1, 1, 0}),
            BFightPos = formation_lib:gen_fight_pos(PosInfo, BFormationType),
            ?DEBUG("PK LINE:~w===>~w hallows_id=~w", [{Id, AllLine}, BFightPos, HallowsId]),
            {ok, DefList0} = role_robot:to_fight_objects(R, [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0]),
            DefList1 = sprite_tree:gen_fight_object(R) ++ hallows_lib:gen_fight_object(R, HallowsId) ++ DefList0,
            DefList = combat_attr:calc(DefList1, ?COMBAT_TYPE_PK, R),
            ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{power => Role#role.power, formation_type => AFormationType, rank => arena_lib:role_rank(Role#role.id)}),
            ReplayInfo = replay_hall:convert(ReplayInfo0, b, R, #{power => R#role_robot.power, formation_type=>BFormationType, rank => arena_lib:role_rank(TarRoleId)}),
            Args = #{on_role_combat_end => {?MODULE, combat_over, [{TarRoleId, TargetName, GName, TarLev, TarFace, IsProvince, FaceUpdateTime, FaceFile}]}, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => TargetName, replay_info => ReplayInfo},
            combat_lib:start_combat(Role, ?COMBAT_TYPE_PK, AttackList, [DefList], Args),
            holiday_return_new:send_return(Role, {RoleId, TarRoleId}, pk),      %% 回归活动任务奖励
            notice:alert(TarRoleId, util:fbin(?T("玩家~ts对你发出了切磋"), [Name])),
            {ok, Role};
        _ ->
            {false, ?T("查找不到目标数据")}
    end;
pk_target(Role = #role{id = RoleId}, TarRoleId, 3, _) -> %% 对方已同意切磋
    case lists:keyfind(TarRoleId, 1, util:get(combat_pk_list, [])) of 
        {TarRoleId, #{agree := ?true, is_province := IsProvince}} ->
            put(combat_pk_list, lists:keydelete(TarRoleId, 1, util:get(combat_pk_list, []))),
            {ok, R = #role_robot{name = TargetName, gname = GName, lev = TarLev, face_id = TarFace, face_update_time = FaceUpdateTime, face_file = FaceFile, m_formation = #m_formation{use_lineup= Id, all_lineups = AllLine, list = List}}} = role_robot:get_role(TarRoleId),
            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
            AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
            AttackList2 = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
            AttackList = combat_attr:calc(AttackList2, ?COMBAT_TYPE_PK, Role),
            #formation_lineup{pos_info = PosInfo, type = BFormationType, hallows_id = HallowsId} = lists:keyfind(Id, #formation_lineup.id, AllLine),
            {_, BFormationLev, _} = list_util:keyfind(BFormationType, 1, List, {1, 1, 0}),
            BFightPos = formation_lib:gen_fight_pos(PosInfo, BFormationType),
            ?DEBUG("PK LINE:~w===>~w hallows_id:~w", [{Id, AllLine}, BFightPos, HallowsId]),
            {ok, DefList0} = role_robot:to_fight_objects(R, [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0]),
            DefList1 = sprite_tree:gen_fight_object(R) ++ hallows_lib:gen_fight_object(R, HallowsId) ++ DefList0,
            DefList = combat_attr:calc(DefList1, ?COMBAT_TYPE_PK, R),
            ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{power => Role#role.power, formation_type => AFormationType, rank => arena_lib:role_rank(Role#role.id)}),
            ReplayInfo = replay_hall:convert(ReplayInfo0, b, R, #{power => R#role_robot.power, formation_type=>BFormationType, rank => arena_lib:role_rank(TarRoleId)}),
            Args = #{on_role_combat_end => {?MODULE, combat_over, [{TarRoleId, TargetName, GName, TarLev, TarFace, IsProvince, FaceUpdateTime, FaceFile}]}, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => TargetName, replay_info => ReplayInfo},
            combat_lib:start_combat(Role, ?COMBAT_TYPE_PK, AttackList, [DefList], Args),
            holiday_return_new:send_return(Role, {RoleId, TarRoleId}, pk),      %% 回归活动任务奖励
            {ok, Role};
        _ ->
            {false, ?T("需要对方同意才能切磋")}
    end.

%% @doc 同意pk
-spec agree_pk_target(#role{}, role_id(), 1..2) -> {false, binary()} | ok.
agree_pk_target(Role, TarRoleId, Agree) ->
    case role_query:pid(by_id, TarRoleId) of 
        {ok, TarPid} ->
            {ok, Robot} = role_convert:do(role_robot, Role),
            role:apply(async, TarPid, {?MODULE, apply_agree_pk_target, [{Robot, Agree}]}),
            ok;
        _ ->
            {false, ?T("对方已下线")}
    end.
apply_agree_pk_target(Role = #role{name = Name}, {#role_robot{id = TarRoleId = {TarRid, TarSrvId}, name = TargetName, lev = TarLev, face_id = TarFace, face_update_time = FaceUpdateTime, face_file = FaceFile}, 1}) ->
    case lists:keyfind(TarRoleId, 1, util:get(combat_pk_list, [])) of 
        {TarRoleId, Info} ->
            put(combat_pk_list, lists:keyreplace(TarRoleId, 1, util:get(combat_pk_list, []), {TarRoleId, Info#{agree := ?true}})),
            sys_conn:pack_send(20016, {TarRid, TarSrvId, TargetName, TarLev, TarFace, FaceUpdateTime, FaceFile}),
            notice:alert(util:fbin(?T("~ts同意了你的切磋请求"), [TargetName])),
            notice:alert(TarRoleId, util:fbin(?T("你同意了~ts的切磋请求"), [Name])),
            {ok, Role};
        _ ->
            notice:alert(TarRoleId, util:fbin(?T("你同意了~ts的切磋请求"), [Name])),
            ok 
    end;
apply_agree_pk_target(#role{name = Name}, {#role_robot{id = TarRoleId, name = _TarName}, _}) ->
    %% notice:alert(util:fbin(?T("~ts拒绝了你的切磋请求"), [TarName])),
    notice:alert(TarRoleId, util:fbin(?T("你拒绝了~ts的切磋请求"), [Name])),
    put(combat_pk_list, lists:keydelete(TarRoleId, 1, util:get(combat_pk_list, []))),
    ok.

%% @doc pk战斗结算处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> ok | {ok, #role{}}.
combat_over(_Role, #combat_result{result = Result, replay_id = ReplayId, hurt_statistics = HurtStatistics}, #combat{}, {_TarRoleId, TargetName, TarGName, TarLev, TarFace, IsProvince, FaceUpdateTime, FaceFile}) ->
    sys_conn:pack_send(20033, {Result, TargetName, TarGName, TarLev, TarFace, FaceUpdateTime, FaceFile, ReplayId, IsProvince, HurtStatistics}),
    ok.
    
%% @doc 切磋分享
-spec share(#role{}, tuple()) -> ok.
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_pk}) ->
    Msg = util:format_ex(?T("实时切磋录像分享~s点击可观看"),
        [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(Role = #role{name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_plunder}) ->
    Msg = util:format_ex(?T("我在神界中进行了一番掠夺，点击看看我的战绩如何~s"),
        [color:format({combat_replay, {Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_sky_ladder}) ->
    Msg = util:format_ex(?T("我在天梯进行了一场战斗，点击观看英勇战况~s"),
        [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_arena}) ->
    Msg = util:format_ex(?T("我分享了~s战斗录像~s，立即点击观看"),
        [color:format({blue, list_to_binary(["[", ?T("竞技场"), "]"])}), color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_guild_war}) ->
    Msg = util:format_ex(?T("来看看我在公会战的表现吧~s"),
        [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_arena_elite}) ->
    Msg = util:format_ex(?T("我分享了~s战斗录像~s，立即点击观看"),
    [color:format({blue, list_to_binary(["[", ?T("段位赛"), "]"])}), color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_star_tower}) ->
    Msg = util:format_ex(?T("试炼塔通关录像分享~s点击可观看"),
        [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, len => 0, msg => Msg}),
    ok;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_planes}) ->
    case combat_replay_mgr:save_chare_replay(ReplayId) of
        false ->
            {false, ?T("录像已过期")};
        _ ->
            Msg = util:format_ex(?T("我在位面玩法中进行了一场战斗，点击观看战况~s"),
                [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
            say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
            ok
    end;
share(Role = #role{id = {_, SrvId}, name = Name}, {ReplayId, ChannelId, TargetName, ?replay_share_type_holiday_arena_team}) ->
    Msg = util:format_ex(?T("我在协力段位赛中进行了一场战斗，点击观看战况~s"),
        [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
    say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
    ok;
share(_Role, _Arg) ->
    ?ERR("不存在的分享类型:~w", [_Arg]),
    ok.

%% 多次挑战输出结果
gm_must_pk(Role, Num) ->
    case get(gm_must_pk_role_id) of
        TarRoleId = {_, _} ->
            {ok, R = #role_robot{name = TargetName, gname = GName, lev = TarLev, face_id = TarFace, m_formation = #m_formation{use_lineup= Id, all_lineups = AllLine, list = List}}} = role_robot:get_role(TarRoleId),
            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
            AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
            AttackList2 = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
            AttackList = combat_attr:calc(AttackList2, ?COMBAT_TYPE_PK, Role),
            #formation_lineup{pos_info = PosInfo, type = BFormationType, hallows_id = HallowsId} = lists:keyfind(Id, #formation_lineup.id, AllLine),
            {_, BFormationLev, _} = list_util:keyfind(BFormationType, 1, List, {1, 1, 0}),
            BFightPos = formation_lib:gen_fight_pos(PosInfo, BFormationType),
            ?DEBUG("PK LINE:~w===>~w hallows_id:~w", [{Id, AllLine}, BFightPos, HallowsId]),
            {ok, DefList0} = role_robot:to_fight_objects(R, [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0]),
            DefList2 = sprite_tree:gen_fight_object(R) ++ hallows_lib:gen_fight_object(R, HallowsId) ++ DefList0,
            DefList = combat_attr:calc(DefList2, ?COMBAT_TYPE_PK, R),
            ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{power => Role#role.power, formation_type => AFormationType, rank => arena_lib:role_rank(Role#role.id)}),
            ReplayInfo = replay_hall:convert(ReplayInfo0, b, R, #{power => R#role_robot.power, formation_type=>BFormationType, rank => arena_lib:role_rank(TarRoleId)}),
            {ok, CRole0} = role_convert:do(combat_role, Role),
            CRole = CRole0#combat_role{conn_pid = 0, watching = ?false, is_auto = true},
            Args = #{on_role_combat_end => {?MODULE, combat_over_gm_must, [{TargetName, Num}]}, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => TargetName, replay_info => ReplayInfo, combat_role => CRole, is_robot => ?true},
            combat_lib:start_combat(Role, ?COMBAT_TYPE_PK, AttackList, [DefList], Args),
            {ok, Role};
        _ ->
            {reply, "没有战斗对象"}
    end.

combat_over_gm_must(_Role = #role{pid = Pid}, #combat_result{result = Result, action_count = Round}, #combat{}, {TargetName, Num}) ->
    NewNum = Num - 1,
    List = util:get(gm_must_pk_combat_result, []),
    Tag = util:if_true(Result == ?COMBAT_RESULT_WIN, win, lose),
    {TagNum, RoundList} = list_util:keyfind(Tag, List, {0, []}),  %% {胜负次数， 每次战斗经历回合}
    NewList = lists:keystore(Tag, 1, List, {Tag, {TagNum + 1, [Round | RoundList]}}),
    ?DEBUG("combat_over_gm_must=== ~w ", [{Num, NewNum}]),
    case NewNum =< 0 of
        true ->
            NewListT = [{T1,  {T2,  lists:sum(T3)/T2}} || {T1, {T2, T3}} <- NewList, T2 =/= 0],  %% 计算平均回合数
            Msg = util:fbin("挑战 ~ts 结果~w", [TargetName, NewListT]),
            sys_conn:pack_send(10399, {?true, Msg}),
	    ?DEBUG("combat_over_gm_must=== ~ts ", [Msg]),
            put(gm_must_pk_combat_result, []);
        _ ->
            put(gm_must_pk_combat_result, NewList),
            role:apply(async, Pid, {?MODULE, gm_must_pk, [NewNum]})
    end,
    ok.
