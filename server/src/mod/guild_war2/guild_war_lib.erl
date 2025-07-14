%%----------------------------------------------------
%% 公会战接口
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war_lib).
-export([
    info/1
    ,get_guild_info/1
    ,get_war_info/1
    ,check_can/1
    ,get_ranks/2
    ,get_cli_ranks/2
    ,get_pos_log_info/2
    ,get_war_log/1
    ,def_info/2
    ,combat/4
    ,combat_over/4
    ,get_end_count/2
    ,get_box_award/2
    ,apply_get_box_award/2
    ,push_box_info/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("guild_war.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("log.hrl").
-include("unit.hrl").
-include("trigger.hrl").
-include("replay_hall.hrl").
-include("item.hrl").

get_end_count(Id, Gid) ->
    case guild_war_mgr:get_state() of
        open ->
            case get_guild_info(Gid) of
                {false, _Msg} -> 0;
                _ ->
                    Count = case guild_war_db:get_sign(Gid) of
                        {ok, #guild_war_sign{defense = Def}} ->
                            case lists:keyfind(Id, #guild_war_role.id, Def) of
                                #guild_war_role{count = CountT} -> CountT;
                                _ -> 0
                            end;
                        _ -> 0
                    end,
                    max(guild_war_data:get_const(challange_time_limit) - Count, 0)
            end;
        _ -> 0
    end.

%% @doc 推送宝箱数据
-spec push_box_info(#role{}) -> ok.
push_box_info(#role{guild_bag = #guild_bag{id = {0, <<>>}}}) -> ok;
push_box_info(#role{id = Id, guild_bag = #guild_bag{id = Gid}}) ->
    {ok, WarBoxEndTime} = guild_lib:elem(Gid, #guild.guild_war_box_end_time),
    {ok, BoxResult} = guild_lib:elem(Gid, #guild.guild_war_relust),
    {ok, WarBoxs} = guild_lib:elem(Gid, #guild.guild_war_box),
    {ok, ActMembers} = guild_lib:elem(Gid, #guild.guild_war_sign),
    Flag = util:if_true(lists:member(Id, ActMembers), ?true, ?false),

    %% 隐藏未被领取奖励
    Fun = fun(T = #guild_war_box{rid = Rid}, Acc) ->
        case Rid > 0  of
            true -> [T | Acc];
            _ -> [T#guild_war_box{item_id = 0, item_num = 0} | Acc]
        end
    end,
    PushWarBoxs = lists:foldl(Fun, [], WarBoxs),

    sys_conn:pack_send(24220, {BoxResult, WarBoxEndTime, Flag, PushWarBoxs}),
    ok.

%% @doc 领取宝箱奖励
-spec get_box_award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_box_award(Role = #role{id = Id, name = Name, guild_bag = #guild_bag{id = Gid}}, Order) ->
    case guild:apply(sync, Gid, {?MODULE, apply_get_box_award, [{get_box_award, Id, Order, Name}]}) of
        {ok, Award} ->
            GL = format:val_to_gain(Award, guild_war_get_box_award),
            {ok, Role1, _} = role_gain:do_mail_and_notice(Role, GL, ?T("联盟战宝箱领取"), ?T("你的背包已满,奖励通过邮件发放，请注意查收"), ?mail_remark_guild_war_box),
            {ok, Role1};
        {false, Msg} ->
            {false, Msg};
        _ ->
            {false, ?T("网络繁忙, 请稍后重试")}
    end.
apply_get_box_award(Guild = #guild{guild_war_box = WarBoxs}, {get_box_award, Id = {Rid, Sid}, Order, Name}) ->
    case check_can_award(Guild, Id, Order) of
        {false, Msg} ->
            {ok, {false, Msg}};
        {ok, GBox = #guild_war_box{item_id = ItemId, item_num = ItemNum}} ->
            NewGBox = GBox#guild_war_box{rid = Rid, sid = Sid, name = Name},
            guild_member:pack_send(Guild, all, 24223, {NewGBox}),
            NewWarBoxs = lists:keyreplace(Order, #guild_war_box.order, WarBoxs, NewGBox),
            {ok, {ok, [{ItemId, ItemNum}]}, Guild#guild{guild_war_box = NewWarBoxs}}
    end.
check_can_award(#guild{guild_war_box_end_time = EndTime, guild_war_box = WarBoxs, guild_war_sign = SignMembers}, Id, Order) ->
    Now = date:unixtime(),
    case lists:keyfind(Order, #guild_war_box.order, WarBoxs) of
        _ when EndTime < Now ->
            {false, ?T("宝箱已过期")};
        #guild_war_box{rid = Rid} when Rid > 0  ->
            {false, ?T("该宝箱已被领取")};
        GBox = #guild_war_box{} ->
            case lists:member(Id, SignMembers) of
                true ->
                    DoList = [{RidT, SidT} || #guild_war_box{rid = RidT, sid = SidT} <- WarBoxs, RidT > 0],
                    case lists:member(Id, DoList) of
                        true ->
                            {false, ?T("您已开启过宝箱，请在下次公会战中继续努力！")};
                        _ ->
                            {ok, GBox}
                    end;
                _ ->
                    {false, ?T("抱歉，您此前被标记为非活跃玩家，不符合开启宝箱条件，请下次积极参与！")}
            end;
        _ ->
            {false, ?T("参数错误, 没有该宝箱")}
    end.

%% @doc 查看防守日志
get_pos_log_info(Gid, Pos) ->
    case guild_war_db:get_sign(Gid) of
        {ok, #guild_war_sign{defense = Def}} ->
            case lists:keyfind(Pos, #guild_war_role.pos, Def) of
                #guild_war_role{power = Power, formation_type = FType, formation_lev = FLev, defense = Defs, def_log = Logs} ->
                    CliLogs = [to_cli_log(Log) || Log <- Logs],
                    {Power, FType, FLev, [{PosT, Bid, Lev, Star, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtData, 0), list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESONATE, ExtData, 0), list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtData, 0)}||{PosT, #guild_war_partner{bid = Bid, lev = Lev, star = Star, ext_data = ExtData}}<-Defs], CliLogs};
                _ ->
                    {0,0,0,[],[]}
            end
    end.
to_cli_log(Log = #guild_war_role_log{defense = Defense}) ->
    NewDefense = [to_cli_log_def(Data) || Data <- Defense],
    Log#guild_war_role_log{defense = NewDefense}.
to_cli_log_def({Pos, Bid, Lev, Star, UseSkin, EndTime}) ->
    to_cli_log_def({Pos, Bid, Lev, Star, UseSkin, EndTime, 0});
to_cli_log_def({Pos, Bid, Lev, Star, UseSkin, EndTime, ResonateLev}) ->
    {Pos, Bid, Lev, Star, UseSkin, EndTime, ResonateLev}.

%% @doc 判断公会是否能解散
check_can(#role{guild_bag = #guild_bag{id = Gid}}) ->
    MatchInfo = guild_war_mgr:get_match_info(),
    case [Win || {Gid1, _, _GName1, _Rank1, Gid2, _, _GName2, _Rank2, _, Win} <- MatchInfo, (Gid1 == Gid andalso Gid2 =/= {0,<<>>}) orelse (Gid2 == Gid andalso Gid1 =/= {0, <<>>})] of
        [] -> true;
        _ ->
            State = guild_war_mgr:get_state(),
            case lists:member(State, [match, match_over, open]) of
                true -> false;
                _ -> true
            end
    end.

%% @doc 查看公会战进行状态
-spec get_war_info(#role{}) -> ok.
get_war_info(#role{guild_bag = #guild_bag{id = Gid}}) ->
    {StatsName, Ts, TimeOut, MatchInfo} = guild_war_mgr:get_state_info(),
    Stats = get_stats_name(StatsName),
    L1 = [1 || {Gid1, _, _GName1, _Rank1, Gid2, _, _GName2, _Rank2, _, _} <- MatchInfo, (Gid1 == Gid andalso Gid2 =/= {0,<<>>}) orelse (Gid2 == Gid andalso Gid1 =/= {0,<<>>})],
    Flag =
    case Gid == {0, <<>>} of
        true -> 0;
        _ ->
            case L1 == [] of
                true -> 0;
                _ -> 1
            end
    end,
    sys_conn:pack_send(24204, {Stats, Flag, Ts div 1000, (Ts+TimeOut) div 1000}),
    ok.
get_stats_name(match) -> 2;
get_stats_name(match_over) -> 3;
get_stats_name(open) -> 4;
get_stats_name(finish) -> 5;
get_stats_name(_) -> 1.

%% @doc  公会战详细信息
-spec info(#role{}) -> ok.
info(#role{guild_bag = #guild_bag{id = {0, <<>>}}}) ->
    notice:alert(?T("未加入公会, 无法进行公会战")),
    ok;
info(Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_war_mgr:get_state() of
        idle ->
            notice:alert(?T("公会战未开始")),
            ok;
        match ->
            notice:alert(?T("正在匹配中")),
            ok;
        _ ->
            case get_guild_info(Gid) of
                {false, Msg} ->
                    notice:alert(Msg);
                G2 ->
                    Result = guild_war_mgr:get_war_result(Gid),
                    {ok, G1} = guild_war_db:get_sign(Gid),
                    RanksT = get_ranks(G1, 3),
                    Ranks = [{Rank, Name}||{Rank, _, _, _, Name, _, _, _}<-RanksT],
                    {Count, _} = get_combat_count(Role),
                    sys_conn:pack_send(24200, {Count, Result, Ranks, G1, G2})
            end
    end.

%% @doc 公会战日志获取
-spec get_war_log(#role{}) -> list().
get_war_log(#role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_war_db:get_sign(Gid) of
        {ok, #guild_war_sign{war_log = L}} ->
            L;
        _ -> []
    end.

%% @doc 公会战绩排行榜
-spec get_ranks(#guild_war_sign{}, pos_integer()) ->list().
get_ranks(#role{guild_bag = #guild_bag{id = Gid}}, Num) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G1} ->
            get_ranks(G1, Num);
        _ -> []
    end;
get_ranks(#guild_war_sign{defense = Defs}, Num) ->
    L = list_util:mkeysort2([{r, #guild_war_role.war_score}, {r, #guild_war_role.star}], Defs),
    Fun = fun(#guild_war_role{id = Id, name = Name, face = Face, lev = Lev, star = Star, war_score = Score, look_id = LookId}, {Acc1, Acc2}) ->
        {Acc1+1, [{Acc1, Id, Face, Lev, Name, Star, Score, LookId}|Acc2]}
    end,
    {_, L1} = lists:foldl(Fun, {1, []}, L),
    {L2, _} = list_util:split(Num, lists:keysort(1, L1)),
    L2.

%% @doc 公会战绩排行榜
-spec get_cli_ranks(#guild_war_sign{}, pos_integer()) ->list().
get_cli_ranks(#role{guild_bag = #guild_bag{id = Gid}}, Num) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G1} ->
            get_cli_ranks(G1, Num);
        _ -> []
    end;
get_cli_ranks(#guild_war_sign{defense = Defs}, Num) ->
    L = list_util:mkeysort2([{r, #guild_war_role.war_score}, {r, #guild_war_role.star}], Defs),
    Fun = fun(#guild_war_role{id = Id, face_update_time = FaceUpdateTime, face_file = FaceFile, name = Name, face = Face, lev = Lev, star = Star, war_score = Score, look_id = LookId}, {Acc1, Acc2}) ->
        {Acc1+1, [{Acc1, Id, Face, Lev, Name, Star, Score, LookId, FaceUpdateTime, FaceFile}|Acc2]}
          end,
    {_, L1} = lists:foldl(Fun, {1, []}, L),
    {L2, _} = list_util:split(Num, lists:keysort(1, L1)),
    L2.

%% @doc 查看指定位置防御信息
-spec def_info(pos_integer(), role_id()) -> ok.
def_info(Pos, Role) ->
    case get_def_info(Pos, Role) of
        WarRole = #guild_war_role{defense = Defense} ->
            CliDefense = [{Pos, GWP#guild_war_partner{ext_data = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtData, 0)}, {?FIGHT_OBJECT_EXTRA_RESONATE, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESONATE, ExtData, 0)}
                        , {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtData, 0)}]}}  || {Pos, GWP = #guild_war_partner{ext_data = ExtData} } <- Defense],
            CliWarRole = WarRole#guild_war_role{defense = CliDefense},
            sys_conn:pack_send(24201, {CliWarRole});
        {false, Msg} ->
            notice:alert(Msg)
    end.

get_def_info(Pos, Role) ->
    case get_guild_info(Role) of
        #guild_war_sign{gid = Gid = {_, Sid}, defense = Defs} ->
            case lists:keyfind(Pos, #guild_war_role.pos, Defs) of
                OldWarRole = #guild_war_role{defense = []} ->
                    case catch cluster_lib:call(Sid, guild_war_db, get_role_defs, [Gid, Pos]) of
                        L when is_list(L) ->
                            guild_war_mgr:info({update_guild_war_role_defs, Gid, Pos, L}),
                            OldWarRole#guild_war_role{defense = L};
                        _ ->
                            OldWarRole
                    end;
                WarRole = #guild_war_role{} -> WarRole;
                _ -> {false, ?T("找不到该防御位信息")}
            end;
        _ ->
            {false, ?T("没有对方信息")}
    end.

%% @doc 公会战开战
-spec combat(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
combat(Role = #role{id = Id, guild_bag = #guild_bag{id = Gid}}, Pos, Hp, Flag) ->
    case can_combat(Role) of
        {false, Msg, Count} -> {false, Msg, Count};
        {ok, Pid, Count, BuffLev} ->
            case ?CALL(Pid, {can_combat, Pos, Gid, Hp, Flag}) of
                {ok, Gid2, Power, GName, GStar} ->
                    case get_def_info(Pos, Role) of
                        WarRole = #guild_war_role{id = RoleId, lev = Rolelev, name = Name, formation_lev = FLev, formation_type = FType, defense = Defs,
                            hallows_id = HallowsId, hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, extra = Extra,
                            hallows_look_id = HallowsLookId, hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_all_look_ids = AllLooksIds} ->
                            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
                            AttackList1 = combat_lib:gen_fight_objects(Role, FightPos),
                            AttackList = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_CHAPTER) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
                            BuffAttrs = guild_war_data:get_buff_attr(BuffLev),
                            AtkGroup = [combat_lib:add_base_attr(FO, BuffAttrs) || FO <- AttackList],

                            Rio = get_rio(Hp),
                            HallowRefine = list_util:keyfind(?guild_war_role_extra_hallow_refine, Extra, 0),
                            {SpriteLev, _SpriteBreak, SpriteAttr, Sprites} = list_util:keyfind(?guild_war_role_extra_sprite_info, Extra, {0, 0, undefined, []}),
                            DefGroup = sprite_tree:gen_fight_object(Rolelev, SpriteLev, SpriteAttr, Sprites) ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine)
                                ++ [gen_fight_object_(Role, RoleId, PosT, Rio, P, FType) || {PosT, P} <- Defs],
                            ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{formation_type => AFormationType, type => ?FORMATION_SYS_TYPE_CHAPTER}),
                            ReplayInfo = replay_hall:convert(ReplayInfo0, b, WarRole, #{formation_type=>FType, sprite_lev => SpriteLev, sprites => Sprites}),
                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{Flag, Gid2, GName, GStar, RoleId, Name, Pos, Hp, Pid, date:unixtime(), Power, AFormationType, AFormationLev}]}, ext_args => [{is_show_panel, false}, {save_replay, true}, {save_replay_other_role_ids, [Gid2]}],
                                formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, FType, FLev}],
                                target_role_name => Name, replay_info => ReplayInfo
                            },
                            AtkGroup1 = combat_attr:calc(AtkGroup, ?COMBAT_TYPE_GUILD_WAR, Role),
                            DefGroup1 = combat_attr:calc(DefGroup, ?COMBAT_TYPE_GUILD_WAR, WarRole),
                            case combat_lib:start_combat(Role, ?COMBAT_TYPE_GUILD_WAR, AtkGroup1, [DefGroup1], Args) of
                                {ok, _} ->
                                    Pid ! {join_combat, Id, Gid},
                                    case Flag == ?false of
                                        true ->
                                            log:save(join, {Role, ?LS("功能玩法"), ?LS("公会战进攻据点")});
                                        _ ->
                                            log:save(join, {Role, ?LS("功能玩法"), ?LS("公会战进攻废墟")})
                                    end,
                                    guild_member:update(Role, {update_day_war_time, guild_war_data:get_const(challange_time_limit) - (Count+1)}),
                                    {ok, Count+1};
                                _Err ->
                                    Pid ! {not_combat, Pos, Gid2},
                                    ?ERR("联盟战进战斗失败:~w", [_Err]),
                                    {false, ?T("进入战斗失败"), Count}
                            end;
                        {false, Msg} ->
                            Pid ! {not_combat, Pos, Gid2},
                            ?ERR("联盟战进战斗失败:~w", [Msg]),
                            {false, Msg, Count}
                    end;
                {false, Msg} ->
                    {false, Msg, Count};
                _ ->
                    {false, ?T("网络繁忙"), Count}
            end
    end.
get_rio(1) -> guild_war_data:get_const(easy_diff_addition);
get_rio(2) -> guild_war_data:get_const(normal_diff_addition);
get_rio(3) -> guild_war_data:get_const(hard_diff_addition);
get_rio(_) -> 1000.
gen_fight_object_(Role, RoleId, Pos, Rio, #guild_war_partner{ext_data = ExtData, base_attr = BaseAttr, skills = Skills,  lev = Lev, break_skills = BreakSkills, set_skills = SetSkills, star = Star, break_lev = BreakLev, bid = Bid, id = PId, all_attr = AllAttr}, FormationType) ->
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    UseSkin = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtData, 0),
    EqmExtra = list_util:keyfind(?FIGHT_OBJECT_EXTRA_EQM, ExtData, []),
    Artifacts = list_util:keyfind(?FIGHT_OBJECT_EXTRA_ARTIFACTS, ExtData, []),
    HolyEqm = list_util:keyfind(?FIGHT_OBJECT_EXTRA_HOLYEQM, ExtData, []),
    EndTime = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESONATE, ExtData, []),
    ResonateLev = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtData, 0),
    Eqm = [#item{id = ItemId, base_id = ItemBid, type = ItemType} || {ItemId, ItemBid, ItemType} <- EqmExtra],
    NewArtifacts = [{APos, item_ver:do(I, #{})}  || {APos, I} <- Artifacts],
    NewHolyEqm = [item_ver:do(I, #{}) || I <- HolyEqm],
    P0 = partner:init_partner(Role, BaseData, PId),
    P1 = partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, break_lev = BreakLev, use_skin = UseSkin}),
    NAttr = attr_calc:base_ratio(Rio, AllAttr),
    P2 = P1#partner{resonate_lev = ResonateLev, all_attr = NAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills, set_skills = SetSkills, eqm = Eqm, artifacts = NewArtifacts, holy_eqm = NewHolyEqm, end_time = EndTime},
    P3 = partner_lib:calc_power(P2),
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P3, combat_lib:is_leader(Pos), RoleId, ?true),
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    FightPos = list_util:keyfind(Pos, FightPosList),
    FO1#fight_object{pos = FightPos}.
can_combat(Role = #role{id = Id, guild_bag = #guild_bag{id = Gid}}) ->
    case guild_war_db:get_sign(Gid) of
        {ok, #guild_war_sign{defense = Defs}} ->
            case lists:keyfind(Id, #guild_war_role.id, Defs) of
                #guild_war_role{} ->
                    case guild_war_mgr:get_state() of
                        open ->
                            {Count, BuffLev} = get_combat_count(Role),
                            case Count >= guild_war_data:get_const(challange_time_limit) of
                                true  -> {false, ?T("挑战次数已用完"), Count};
                                _ ->
                                    case ets:lookup(guild_war_zone, Gid) of
                                        [{_, Pid}] ->
                                            {ok, Pid, Count, BuffLev};
                                        _ ->
                                            {false, ?T("战场正在启动，请稍后..."), Count}
                                    end
                            end;
                        _ ->
                            {false, ?T("当前状态不能进行战斗"), 0}
                    end;
                _ ->
%%                    {false, ?T("由于您在公会战匹配后加入该公会，因此无法参加本次公会战"), 0}
                    {false, ?T("您在公会战匹配后入会或此前为不活跃状态，因此无法参战"), 0}
            end;
        _ ->
            {false, ?T("找不到对手"), 0}
    end.


get_atks(Role) ->
    #formation_lineup{pos_info = PosInfo} = formation_lib:query_formation_info(Role),
    Fun = fun(#formation_pos{pos = Pos, id = PId}) ->
            case partner_lib:get_partner(Role, PId) of
                #partner{bid = Bid, star = Star, lev = Lev, use_skin = UseSkin, end_time = EndTime, resonate_lev = ResonateLev} ->
                    {true, {Pos, Bid, Lev, Star, UseSkin, util:if_true(EndTime > 0, 1, 0), ResonateLev}};
                _ -> false
            end
          end,
    lists:filtermap(Fun, PosInfo).

to_war_log(Flag1, Flag2, Time, Id1, Name1, Id2, Name2, Gid, GName, IntArgs, StrArgs) ->
    #guild_war_log{
        flag1 = Flag1
        ,flag2 = Flag2
        ,time = Time
        ,id1 = Id1
        ,name1 = Name1
        ,id2 = Id2
        ,name2 = Name2
        ,gid = Gid
        ,gname = GName
        ,int_args = IntArgs
        ,str_args = StrArgs
    }.

get_award(?COMBAT_RESULT_WIN, 3) -> guild_war_data:get_const(win_strongholds_reward_hard);
get_award(?COMBAT_RESULT_WIN, 2) -> guild_war_data:get_const(win_strongholds_reward_normal);
get_award(?COMBAT_RESULT_WIN, _) -> guild_war_data:get_const(win_strongholds_reward_easy);
get_award(?COMBAT_RESULT_LOSE, 3) -> guild_war_data:get_const(lose_strongholds_reward_hard);
get_award(?COMBAT_RESULT_LOSE, 2) -> guild_war_data:get_const(lose_strongholds_reward_normal);
get_award(?COMBAT_RESULT_LOSE, _) -> guild_war_data:get_const(lose_strongholds_reward_easy).

%% @doc 战斗结算处理
combat_over(Role = #role{id = Id, name = Name, guild_bag = #guild_bag{post = Post, id = Gid, pid = GPid, name = GName2},
    partner_bag = #partner_bag{partner_list = PartnerList}},
    #combat_result{replay_info = ReplayInfo, result = Result, replay_id = ReplayId, total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    Combat = #combat{target_role_name = TargetName},
    {Flag, Gid2, GName, GStar, RoleId, RName, Pos, Hp, Pid, StartTime, Power, AFormationType, AFormationLev}) ->
    Now = date:unixtime(),

    LogFlag = util:if_true(Flag == ?false, 1, 2),
    WarLog1 = to_war_log(1, LogFlag, Now, Id, Name, RoleId, RName, Gid2, GName, [{3, GStar}], []),
    WarLog2 = to_war_log(0, LogFlag, Now, RoleId, RName, Id, Name, Gid, GName2, [{6, GStar}], []),

    LogData = to_log_data(Role, Hp, Now, util:if_true(Result == ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE, ?COMBAT_RESULT_WIN), AFormationType, AFormationLev, get_atks(Role)),
    Pid ! {combat_over, Flag, Gid, Id, Result, Gid2, Pos, Hp, ReplayInfo, Power, LogData, WarLog1, WarLog2},

    Time = Now - StartTime,
    Award = get_award(Result, Hp),
    Msg =
    case Result == ?COMBAT_RESULT_WIN of
        true ->
            WarScores = guild_war_data:get_warscores(Pos),
            AddScort = list_util:keyfind(Hp, WarScores, 0),
            PostName = case guild_data:get_position(Post) of
                           #guild_position{name = PostNameT} -> PostNameT;
                           _ -> ?T("成员")
                       end,
            case Flag == ?false  of
                true ->
                    DefName = get_def_name(Gid2, RName),
                    NoticeMsg = color:msg(?T("捷报！~ts~ts攻克~ts公会的~ts防守据点，成功为公会赢得~ts颗胜利之星！~ts"), [PostName, {role, Name}, {string, {red, GName}},{string, {red, DefName}}, {string, {blue, Hp}}, {href, {?click_type_guild_war, green, [], ?T("【我要参与】")}}]),
                    notice:broadcast(guild, {GPid, true}, sys_guild, NoticeMsg);
                _ -> ok
            end,
            MsgT = util:fbin(?T("在公会战中获得~w颗星。"), [Hp]),
            guild_handle:add_guild_log(RoleId, Name, GPid, MsgT, ?guild_war_log),
            util:fbin(?T("公会战进攻胜利:~w"), [Pos]);
        _ ->
            MsgT = util:fbin(?T("在公会战中进攻失败。"), []),
            guild_handle:add_guild_log(RoleId, Name, GPid, MsgT, ?guild_war_log),
            util:fbin(?T("公会战进攻失败:~w"), [Pos])
    end,
    FireRole = role_trigger:fire(#evt_guild_war_join{}, Role),
    {ok, DropRole, _} = drop_lib:gain_combat_drop(FireRole, Combat, Result, Award, ?log_guild_war, Msg),

    BestPartnerId =
        case lists:reverse(lists:keysort(2, PartnerDpsList)) of
            [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
            _ -> 0
        end,
    {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
        case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
            #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                {BestPartnerId, Bid, Lev, Star, UseSkin};
            _ ->
                {BestPartnerId, 0, 0, 0, 0}
        end,

    sys_conn:pack_send(24203, {Result, Time, Award, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, ReplayId}),
    {ok, DropRole};
combat_over(Role = #role{id = RoleId, name = Name, guild_bag = #guild_bag{id = Gid, name = GName},
    partner_bag = #partner_bag{partner_list = PartnerList}},
    #combat_result{result = Result, replay_id = ReplayId, total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    Combat = #combat{target_role_name = TargetName}, {Pid, StartTime}) ->
    Now = date:unixtime(),

    WarLog1 = to_war_log(1, 0, Now, RoleId, Name, {0, <<>>}, <<>>, {0, <<>>}, <<>>, [], []),
    WarLog2 = to_war_log(0, 0, Now, {0,<<>>}, <<>>, RoleId, Name, Gid, GName, [], []),

    Pid ! {combat_over, Gid, Result, RoleId, WarLog1, WarLog2},
    Time = Now - StartTime,
    {Award, Msg} =
        case Result == ?COMBAT_RESULT_WIN of
            true ->
                {guild_war_data:get_const(win_guard_reward), ?T("公会战进攻npc胜利")};
            _ ->
                {guild_war_data:get_const(lose_guard_reward), ?T("公会战进攻npc失败")}
        end,
    {ok, DropRole, _} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_LOSE, Award, ?log_guild_war, Msg),
    sys_conn:pack_send(24211, {Result, Time, Award}),
    BestPartnerId =
        case lists:reverse(lists:keysort(2, PartnerDpsList)) of
            [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
            _ -> 0
        end,
    {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
        case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
            #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                {BestPartnerId, Bid, Lev, Star, UseSkin};
            _ ->
                {BestPartnerId, 0, 0, 0, 0}
        end,
    sys_conn:pack_send(24203, {Result, Time, Award, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, ReplayId}),

    {ok, DropRole}.

to_log_data(Role, Hp, Now, Result, AFormationType, AFormationLev, Defs) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #guild_war_role_log{
        id = Role#role.id      %% 角色信息
        ,name = Role#role.name       %% 角色名称
        ,lev = Role#role.lev           %% 等级
        ,face = Role#role.face_id          %% 头像
        ,power = Role#role.power          %% 战力
        ,formation_type = AFormationType %% 阵法类型
        ,formation_lev = AFormationLev  %% 阵法等级
        ,time = Now           %% 时间
        ,result = Result         %% 防守结果
        ,hp = Hp             %% 挑战的星数
        ,defense = Defs             %% 进攻阵容

        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
    }.

get_def_name({_, Sid}, RName) ->
    L = string_util:explode(Sid, "_"),
    Int = ?l2i(lists:last(L)),
    util:fbin(?T("[S~w]~ts"), [Int, RName]).

%% 获取公会战对手公会信息
get_guild_info(#role{guild_bag = #guild_bag{id = Gid}}) ->
    get_guild_info(Gid);
get_guild_info(Gid) ->
    case guild_war_db:get_match_info(Gid) of
        undefined ->
            {false, util:fbin(?T("公会活跃人数不足~w人，本轮公会战不参与"), [guild_war_data:get_const(active_member_num)])};
        Gid2 ->
            case guild_war_db:get_sign(Gid2) of
                {ok, G = #guild_war_sign{}} ->
                    G;
                _ ->
                    ?DEBUG("本盟id:~w, 对手盟:~w", [Gid, Gid2]),
                    {false, ?T("本轮公会战未匹配到对手")}
            end
    end.

%% 获取已挑战次数
get_combat_count(#role{id = RoleId, guild_bag = #guild_bag{id = Gid}}) ->
    case guild_war_db:get_sign(Gid) of
        {ok, #guild_war_sign{defense = Def, buff_lev = BuffLev}} ->
            case lists:keyfind(RoleId, #guild_war_role.id, Def) of
                #guild_war_role{count = CountT} -> {CountT, BuffLev};
                _ -> {0, 0}
            end;
        _ -> {0, 0}
    end.
