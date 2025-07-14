%%----------------------------------------------------
%%
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war).
-export([
    to_guild_war_role/1
    ,do_guild_war_sign/2
    ,do_open/1
    ,do_match/2
    ,sys_match/1
    ,do_add/3
    ,guild_war_award/1
    ,push_ref_status/3
    ,push_ref_hp/1
    ,push_add_log/1
    ,get_guild_member_info/0
    ,guild_ward_put_into_market/2
]).
-include("common.hrl").
-include("role_match.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("guild_war.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("trigger.hrl").
-include("mail.hrl").
-include("combat.hrl").
-include("item.hrl").
-include("sprite.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-include_lib("guild_marketplace.hrl").
-include_lib("guild_skill.hrl").

%% @doc 进入匹配阶段时, 初步加载联盟战报名数据，后续分段加载角色数据
-spec get_guild_member_info() -> list().
get_guild_member_info() ->
    Fun = fun(G, Acc) ->
        case get_guild_member_info(G) of
            {GInfo, Ids} ->
                [{GInfo, Ids}|Acc];
            _ ->
                Acc
        end
    end,
    ets:foldl(Fun, [], guild_list).
get_guild_member_info(#guild{id = Gid, lev = Lev, name = Gname, members = Members, power = AvgPower}) ->
    case Lev >= guild_war_data:get_const(limit_lev) of
        false ->
            false;
        _ ->
            Now = date:unixtime(),
            LimitTime = Now - ?day_s(guild_war_data:get_const(active_member_condition)),
            ActMembers = [IdT ||#guild_member{id = IdT, login_time = LoginTime} <- Members, LoginTime > LimitTime],
            ActMemberNum = length(ActMembers),
            LastMatchs =
                case ets:lookup(guild_war_guild_match, Gid) of
                    [{_, LastMatchst}|_] -> LastMatchst;
                    _ -> {0, <<>>}
                end,
            case ActMemberNum < guild_war_data:get_const(active_member_num) of
                true ->
                    false;
                _ ->
                    G = #guild_war_sign{
                        gid = Gid
                        ,gname = Gname
                        ,last_matchs = LastMatchs
                        ,avg_power = AvgPower
                        ,group_id = sys_env:get(group_id)
                        ,srv_name = sys_env:get(zone_name)
                        ,rank = guild_rank:get_rank_idx(Gid)
                        ,lev = Lev
                    },
                    {G, ActMembers}
            end
    end.

%% @doc 加载联盟战角色数据
-spec to_guild_war_role(role_id()) -> #guild_war_role{} | false.
to_guild_war_role(RId)  ->
    case role_robot:lookup(RId) of
        {ok, RoleRobot = #role_robot{face_update_time = FaceUpdateTime, face_file = FaceFile, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak}, partners = Partners, name = Name, lev = Lev, face_id = FaceId,
            m_formation = #m_formation{use_lineup = Id, all_lineups = AllLine, list = FormationList}, look_id = LookId, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}} ->
            case lists:keyfind(Id, #formation_lineup.id, AllLine) of
                #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} ->
                    Formationlev =
                        case lists:keyfind(FormationType, 1, FormationList) of
                            {_, FormationLevT, _} -> FormationLevT;
                            _ -> 1
                        end,
                    {Poss, Power} = to_guild_partner(PosInfo, [], 0, Partners),
                    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(RoleRobot, HallowsId),
                    HallowsRefine = hallows_lib:get_hallows_refine(RoleRobot, HallowsId),
                    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(RoleRobot, ?FORMATION_SYS_TYPE_CHAPTER),
                    Extra = [{?guild_war_role_extra_hallow_refine, HallowsRefine}, {?guild_war_role_extra_sprite_info, {SpriteLev, SpriteBreak, SpriteAttr, Sprites}}],
                    #guild_war_role{
                        id = RId,
                        name = Name,
                        lev = Lev,
                        face = FaceId,
                        formation_type = FormationType,
                        formation_lev = Formationlev,
                        defense = Poss,
                        power = Power,
                        hallows_id = HallowsId,
                        hallows_lev = HallowsLev,
                        hallows_skill_lev = HallowsSkillLev,
                        hallows_look_id = HallowsLookId,
                        hallows_all_look_ids = HallowsLookIds,
                        hallows_lucky = HallowsLucky,
                        hallows_seal = HallowsSeal,
                        extra = Extra,
                        look_id = LookId,
                        face_update_time = FaceUpdateTime,
                        face_file = FaceFile,
                        break_groups = BreakGroups
                    };
                _ ->
                    ?ERR("未布阵的成员:~w", [{RId}]),
                    false
            end;
        _ ->
            ?ERR("找不到玩家数据:~w", [{RId}]),
            false
    end.
to_guild_partner([], L, Power, _Partners) -> {L, Power};
to_guild_partner([#formation_pos{pos = Pos, id = PartnerId}|Other], L, Power, Partners) ->
    case lists:keyfind(PartnerId, #partner.id, Partners) of
        P = #partner{power = Power1} ->
            WarP = to_guild_partner(P),
            to_guild_partner(Other, [{Pos, WarP}|L], Power+Power1, Partners);
        _ ->
            to_guild_partner(Other, L, Power, Partners)
    end.
to_guild_partner(#partner{bid = Bid, resonate_lev = ResonateLev, use_skin = UseSkin, id = PId, lev = Lev, break_lev = BreakLev, star = Star, set_skills = SetSkill, base_attr = BaseAttr, all_attr = AllAttr, skills = Skills, break_skills = BreaksSkills, eqm = Eqm, holy_eqm = HolyEqm, artifacts = Artifacts, end_time = EndTime}) ->
    ExtData = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}, {?FIGHT_OBJECT_EXTRA_EQM, [{ItemId, ItemBid, ItemType} ||#item{id = ItemId, base_id = ItemBid, type = ItemType} <- Eqm]}, {?FIGHT_OBJECT_EXTRA_ARTIFACTS, Artifacts}, {?FIGHT_OBJECT_EXTRA_HOLYEQM, HolyEqm}, {?FIGHT_OBJECT_EXTRA_RESONATE, util:if_true(EndTime > 0, 1, 0)}
                , {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}],
    #guild_war_partner{ext_data = ExtData, bid = Bid, id = PId, lev = Lev, break_lev = BreakLev, star = Star, set_skills = SetSkill, base_attr = BaseAttr, all_attr = AllAttr, skills = Skills, break_skills = BreaksSkills}.

%% 加载联盟战联盟数据
-spec do_guild_war_sign(#guild_war_sign{}, list()) -> #guild_war_sign{} | false.
do_guild_war_sign(GuildWarSign, L2) ->
    WarRoleNum = length(L2),
    GuildWarRole2 = set_pos(list_util:keyresort(#guild_war_role.power, L2), 1, []),
    NGuildWarSign = GuildWarSign#guild_war_sign{
        def_num = WarRoleNum
        ,defense = GuildWarRole2
    },
    guild_war_db:update_ets(guild_war_sign, NGuildWarSign),
    NGuildWarSign.
set_pos([], _Pos, L) -> L;
set_pos([GuildRole | Other], Pos, L) ->
    set_pos(Other, Pos + 1, [GuildRole#guild_war_role{pos = Pos} | L]).

%% @doc 结算处理
guild_war_award(Guild = #guild{id = Gid, pid = GPid, leader_id = LeaderId, name = GName, members = Members}) ->
    MatchInfo = guild_war_mgr:get_match_info(),
    Result =
        case [Win || {Gid1, _, _GName1, _Rank1, Gid2, _, _GName2, _Rank2, _, Win} <- MatchInfo, Gid1 == Gid orelse Gid2 == Gid] of
            [Gid] ->
%%            MailItems = guild_war_data:get_const(guild_win_reward),
%%            {Assets, Items} = format:split_assets_items(MailItems),
                Fun = fun(#guild_member{id = MemId}) ->
                    role:pack_send(MemId, 24214, {2})
%%                mail:send(MemId, {?T("公会战胜利奖励"),color:msg(?T("尊敬的冒险者，您的公会~ts在公会战中获得胜利！这是公会中大家的努力，特此予以所有成员奖励，大家辛苦啦！o(*>∀<)o"), [{string, {red, GName}}]), Assets, Items, ?T("公会战胜利奖励")})
                      end,
                [Fun(M) || M <- Members],
                MsgLog1 = util:fbin(?T("您的公会在公会战中获得胜利！这是公会中大家的努力，大家辛苦啦！o(*>∀<)o"), []),
                guild_handle:add_guild_log(LeaderId, GName, GPid, MsgLog1, ?guild_war_log),
                case guild_war_db:get_sign(Gid) of
                    {ok, #guild_war_sign{avg_power = Power}} ->
                        guild_ward_put_into_market(Gid, Power);
                    _ ->
                        ok
                end,
                2;
        [Temp] when Temp=/= {0, <<>>} ->
%%            MailItems = guild_war_data:get_const(guild_lose_reward),
%%            {Assets, Items} = format:split_assets_items(MailItems),
            Fun = fun(#guild_member{id = MemId}) ->
                role:pack_send(MemId, 24214, {1})
%%                mail:send(MemId, {?T("公会战失败奖励"),color:msg(?T("尊敬的冒险者，很遗憾，您的公会~ts在公会战中不敌对手(ノω｀;)。不过不要气馁，这些小小奖励希望冒险者能打起精神继续努力，在下次公会战中争取胜利！"), [{string, {red, GName}}]), Assets, Items, ?T("公会战失败奖励")})
            end,
            [Fun(M) || M <- Members],
            MsgLog2 = util:fbin(?T("您的公会在公会战中不敌对手(ノω｀;)。不过不要气馁，希望冒险者能打起精神继续努力，在下次公会战中争取胜利！"), []),
            guild_handle:add_guild_log(LeaderId, GName, GPid, MsgLog2, ?guild_war_log),
            1;
        _ ->
            Fun = fun(#guild_member{id = MemId}) ->
                role:pack_send(MemId, 24214, {3})
            end,
            [Fun(M) || M <- Members],
            3
    end,
    NewGuild =
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{defense = Defense}} ->
            L = guild_war_lib:get_ranks(G, 100),
            TarGName =
            case guild_war_db:get_match_info(Gid) of
                undefined ->
                    undefined;
                TarGid ->
                    case guild_war_db:get_sign(TarGid) of
                        {ok, #guild_war_sign{gname = TarName}} -> TarName;
                        _ -> undefined
                    end
            end,

            Fun2 = fun({Rank, RoleId, _, _, _, _, Score, _}) ->
                case Score>0 of
                    true ->
                        catch room_feat_mgr:info({guild_war_rank_do_feat, RoleId, GName, TarGName, Score, Rank}),
                        MailItems2 = guild_war_data:get_award(Rank),
                        {Assets2, Items2} = format:split_assets_items(MailItems2),
                        mail:send(RoleId, {?T("公会战战绩奖励"),color:msg(?T("尊敬的冒险者，您在公会战中的活跃且英勇的挑战表现，公会内战绩排名第~ts名（战绩值~ts）！对于您对公会作出的贡献，特此发放奖励！大家一起干杯！（　ﾟ∀ﾟ）つ口"), [{string, {blue, Rank}},{string, {blue, Score}}]), Assets2, Items2, ?T("公会战战绩奖励")});
                    _ -> ok
                end
            end,
            [Fun2(M) || M <- L],

            case Result of
                2 -> catch room_feat_mgr:info({guild_war_do_feat, [PushId || #guild_war_role{id = PushId, count = CountT}<- Defense, CountT > 0]});
                _ -> ok
            end,

            do_mak_war_box(Guild, Result);
        _ ->
            Guild
    end,
    {ok, NewGuild}.

%% 生成公会宝箱
do_mak_war_box(Guild = #guild{id = Gid, members = Members}, Result) ->
    case guild_war_db:get_match_info(Gid) of
        {GIdT, _Sid} when GIdT > 0 ->
            BoxResult = get_box_result(Result),

            %% 可领取宝箱的玩家id
            Now = date:unixtime(),
            LimitTime = Now - ?day_s(guild_war_data:get_const(active_member_condition)),
            ActMembers = [IdT ||#guild_member{id = IdT, login_time = LoginTime} <- Members, LoginTime > LimitTime],

            BoxNum = length(ActMembers),

            %% 计算宝箱奖励内容
            MustBoxs = get_must_box(BoxResult, BoxNum),
            MustNum = length(MustBoxs),
            BoxRandList = do_rand_box(BoxResult, BoxNum, MustNum),
            AllBoxs = util:shuffle(MustBoxs ++ BoxRandList),
            WarBoxs = to_war_boxs(BoxNum, AllBoxs, []),


            %% 宝箱结束时间
            WarBoxEndTime = Now + guild_war_data:get_const(box_time_limit),

            [role:apply(async, Pid, {guild_war_lib, push_box_info, []}) || #guild_member{pid = Pid} <- Members],

            Guild#guild{guild_war_box_end_time = WarBoxEndTime, guild_war_relust = BoxResult, guild_war_box = WarBoxs, guild_war_sign = ActMembers};
        _ ->
            Guild
    end.

%% 转换为宝箱数据
to_war_boxs(BoxNum, _AllBoxs, L) when BoxNum =< 0 -> L;
to_war_boxs(_BoxNum, [], L) -> L;
to_war_boxs(BoxNum, [{ItemId, ItemNum} | AllBoxs], L) ->
    to_war_boxs(BoxNum - 1, AllBoxs, [#guild_war_box{order = BoxNum, item_id = ItemId, item_num = ItemNum} | L]).

%% 随机选取宝箱奖励
do_rand_box(_BoxResult, BosNum, MustNum) when MustNum >= BosNum -> [];
do_rand_box(BoxResult, BosNum, MustNum) ->
    Num = BosNum - MustNum,
    RandList = guild_war_data:get_war_box_2(BoxResult),
    [{ItemId, ItemNum} || {ItemId, ItemNum, _} <- list_util:keyrand_more2(RandList, 3, Num)].

%% 判断必出的宝箱奖励
get_must_box(Result, BosNum) ->
    L = [{ItemId, ItemNum, Num} || {[MinNum, MaxNum], ItemId, ItemNum, Num} <- guild_war_data:get_war_box_1(Result), BosNum>=MinNum andalso BosNum=<MaxNum],
    do_make_must_box(L, []).
do_make_must_box([], L) -> L;
do_make_must_box([{_ItemId, _ItemNum, Num} | L], L2) when Num =< 0 ->
    do_make_must_box(L, L2);
do_make_must_box([{ItemId, ItemNum, Num} | L], L2) ->
    do_make_must_box([{ItemId, ItemNum, Num - 1} | L], [{ItemId, ItemNum} | L2]).

get_box_result(1) -> 0;
get_box_result(2) -> 1;
get_box_result(3) -> 1;
get_box_result(_) -> 0.


%% @doc 公会战战场开启处理
-spec do_open(list()) -> ok.
do_open(MatchInfo) ->
    [do_open(Gid1, Gid2) || {Gid1, _, _GName1, _Rank1, Gid2, _, _GName2, _Rank2, _, {0, <<>>}} <- MatchInfo].
do_open({0, <<>>}, _Gid2) -> ok;
do_open(_Gid1, {0, <<>>}) -> ok;
do_open(Gid1, Gid2) ->
    ?INFO("公会战管理进程正在启动~w", [{Gid1, Gid2}]),
    G1 = case ets:lookup(guild_war_sign, Gid1) of
             [T|_] -> T;
             _ -> #guild_war_sign{}
         end,
    G2 = case ets:lookup(guild_war_sign, Gid2) of
             [T2|_] -> T2;
             _ -> #guild_war_sign{}
         end,
    guild_war_zone:start_link(G1, G2).

%% @doc 公会战人数不够补充机器人处理
do_add(G1 = #guild_war_sign{defense = Defense}, Num, {_, Sid}) ->
    L = do_add_match(lists:sort([PowerT || #guild_war_role{power = PowerT} <- Defense, PowerT >= ?role_match_min_power]), Num, 0, []),
    GuildWarRole = to_guild_war_role(L, []),
    GuildWarRole2 = do_add(GuildWarRole, Num, [], 1),
    GuildWarRole3 = set_pos(list_util:keyresort(#guild_war_role.power, GuildWarRole2), length(Defense) + 1, []),
    NewG = G1#guild_war_sign{defense = Defense ++ GuildWarRole3},
    guild_war_db:update_ets(guild_war_sign, NewG),
    ?INFO("===工会id:~w, ~ts联盟人数不足，补足机器人数量~w, 真实补足数量:~w, ~w", [G1#guild_war_sign.gid, G1#guild_war_sign.gname, Num, length(L), length(GuildWarRole3)]),
    cluster_lib:cast(Sid, guild_war_db, update_ets, [guild_war_sign, NewG]).

%%    MinPower = lists:min([PowerT || #guild_war_role{power = PowerT} <- Defense, PowerT >= ?role_match_min_power]), %% 确保能找到机器人,增加战力值的判断
%%    LimitMinPower = trunc(MinPower * 0.8),
%%    LimitMaxPower = trunc(MinPower * 1.2),
%%    ?DEBUG("===~ts联盟人数不足，补足机器人数量~w", [G1#guild_war_sign.gname, Num]),
%%    case ets:select(role_match, ets:fun2ms(fun(#role_match{id = IdT, power = Power}) when Power >= LimitMinPower andalso Power =< LimitMaxPower -> IdT end), Num) of
%%        {L, _}  ->
%%            GuildWarRole = to_guild_war_role(L, []),
%%            GuildWarRole2 = do_add(GuildWarRole, Num, [], 1),
%%            GuildWarRole3 = set_pos(list_util:keyresort(#guild_war_role.power, GuildWarRole2), length(Defense) + 1, []),
%%            NewG = G1#guild_war_sign{defense = Defense ++ GuildWarRole3},
%%            guild_war_db:update_ets(guild_war_sign, NewG),
%%            cluster_lib:cast(Sid, guild_war_db, update_ets, [guild_war_sign, NewG]);
%%        _ ->
%%            ?ERR("===~ts联盟人数不足，补足机器人数量~w，查找机器人数据失败, 战力区间:~w", [G1#guild_war_sign.gname, Num, {LimitMinPower, LimitMaxPower}]),
%%            ok
%%    end.
do_add_match(_, Num, 5, MatchList) ->
    ?INFO("联盟战人数补足5轮都没找到符合的人数，本服玩家可能人少，对整个ets做数据比对:~w", [{Num, length(MatchList)}]),
    L = ets:tab2list(role_match),
    L2 = lists:keysort(2, [{IdT, Power} || #role_match{id = IdT, power = Power} <- L]),
    {L3, _} = list_util:split(Num, L2),
    [IdT || {IdT, _} <- L3];
do_add_match([], Num, _, MatchList) ->
    case length(MatchList) >= Num of
        true -> MatchList;
        _ ->
            ?INFO("联盟战本盟参战人员都匹配完了也没找到符合的人数，本服玩家可能人少，对整个ets做数据比对:~w", [{Num, length(MatchList)}]),
            L = ets:tab2list(role_match),
            L2 = lists:keysort(2, [{IdT, Power} || #role_match{id = IdT, power = Power} <- L]),
            {L3, _} = list_util:split(Num, L2),
            [IdT || {IdT, _} <- L3]
    end;
do_add_match([MinPower | PowerList], Num, DoCount, MatchList) ->
    LimitMinPower = trunc(MinPower * 0.8),
    LimitMaxPower = trunc(MinPower * 1.2),
    case ets:select(role_match, ets:fun2ms(fun(#role_match{id = IdT, power = Power}) when Power >= LimitMinPower andalso Power =< LimitMaxPower -> IdT end), Num) of
        {L, _}  ->
            DoList = [IdTemp || IdTemp <- L, not lists:member(IdTemp, MatchList)],
            {NewMatchList, _} = list_util:split(Num, MatchList ++ DoList),
            case length(NewMatchList) >= Num of
                true -> NewMatchList;
                _ ->
                    do_add_match(PowerList, Num, DoCount + 1, NewMatchList)
            end;
        _ ->
            do_add_match(PowerList, Num, DoCount + 1, MatchList)
    end.
do_add(_GuildWarRole, 0, L, _NameNum) ->
    L;
do_add(GuildWarRole, Num, L, NameNum) ->
    Num1 = length(GuildWarRole),
    Num2 = Num rem Num1,
    GetNum = util:if_true(Num2 == 0, Num1, Num2),
    AddT = lists:nth(GetNum, GuildWarRole),
    Add = AddT#guild_war_role{name = util:fbin(?T("盟军支援~w号"), [NameNum])},
    do_add(GuildWarRole, Num-1, [Add | L], NameNum + 1).

%% @doc 匹配逻辑
%% 1、公会公会总数少于8 一起匹配随机一个轮空
%% 2、公会公会总数大于等于8 取4个两两匹配 剩余的再次匹配
-spec do_match(list(), list()) -> list().
do_match(Guilds, L) when length(Guilds) < 8 ->  %% 公会总数少于8的匹配(一起匹配 随机轮空)
    do_match3(Guilds, L);
do_match(Guilds, L) ->
    {DoList, EndList} = list_util:split(4, Guilds),
    MatchList = do_match2(DoList, L),
    do_match(EndList, MatchList).

%% 4个以内的公会匹配直接枚举处理
do_match2([], L) -> L;
do_match2(DoList = [Guilds | _], L) when length(DoList) == 1 ->
    [{Guilds, #guild_war_sign{}}|L];
do_match2([Guilds1, Guilds2], L) ->
    [{Guilds1, Guilds2}|L];
do_match2([G1 = #guild_war_sign{last_matchs = {0,<<>>}}, G2, G3], L) ->
    [{G1, G3}, {G2, #guild_war_sign{}}|L];
do_match2([G1, G2, G3], L) ->
    [{G2, G3}, {G1, #guild_war_sign{}}|L];
do_match2([G1 = #guild_war_sign{last_matchs = LastMatch1}, G2 = #guild_war_sign{gid = Gid2}, G3, G4], L) ->
    AddL =
    if
        LastMatch1 == Gid2 -> [{G1, G3}, {G2, G4}];
        true -> [{G1, G2}, {G3, G4}]
    end,
    AddL ++ L.

do_match3(Guilds, L) when length(Guilds) =< 4 -> do_match2(Guilds, L);
do_match3([G1 = #guild_war_sign{last_matchs = {0, <<>>}}, G2 | Other], L) ->
    do_match3(Other, [{G1, G2}|L]);
do_match3([G1 = #guild_war_sign{last_matchs = Gid}, G2 = #guild_war_sign{gid = Gid}, G3 | Other], L) ->
    do_match3([G2|Other], [{G1, G3}|L]);
do_match3([G1, G2| Other], L) ->
    do_match3(Other, [{G1, G2}|L]).

%% @doc 匹配阶段 各公会上传公会战数据
-spec sys_match(#guild{}) -> ok.
sys_match(#guild{id = Gid, lev = Lev, name = Gname, members = Members, power = Power}) ->
    case Lev >= guild_war_data:get_const(limit_lev) of
        false ->
            ok;
        _ ->
            Now = date:unixtime(),
            LimitTime = Now - ?day_s(guild_war_data:get_const(active_member_condition)),
            ActMemberNum = length([IdT ||#guild_member{id = IdT, login_time = LoginTime} <- Members, LoginTime > LimitTime]),
            LastMatchs =
                case ets:lookup(guild_war_guild_match, Gid) of
                    [{_, LastMatchst}] -> LastMatchst;
                    _ -> {0, <<>>}
                end,
            case ActMemberNum < guild_war_data:get_const(active_member_num) of
                true ->
                    ok;
                _ ->
                    GuildWarRole = to_guild_war_role(Members, []),
                    WarRoleNum = length(GuildWarRole),
%%                    AllPower = lists:sum([PowerT || #guild_war_role{power = PowerT} <- GuildWarRole]),
                    GuildWarRole2 = set_pos(list_util:keyresort(#guild_war_role.power, GuildWarRole), 1, []),
%%                    AvgPower = erlang:trunc(Power / ActMemberNum),
                    AvgPower = Power,
                    GuildWarSign = #guild_war_sign{
                        gid = Gid
                        ,gname = Gname
                        ,def_num = WarRoleNum
                        ,defense = GuildWarRole2
                        ,last_matchs = LastMatchs
                        ,avg_power = AvgPower
                        ,group_id = sys_env:get(group_id)
                        ,srv_name = sys_env:get(zone_name)
                        ,rank = guild_rank:get_rank_idx(Gid)
                        ,lev = Lev
                    },
                    guild_war_db:update_ets(guild_war_sign, GuildWarSign),
                    ok
            end
    end.
to_guild_war_role([], L) -> L;
to_guild_war_role([RId = {_, _} | Other], L)  ->
    case role_robot:lookup(RId) of
        {ok, RoleRobot = #role_robot{face_update_time = FaceUpdateTime, face_file = FaceFile, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak},
            partners = Partners, name = Name, lev = Lev, face_id = FaceId, m_formation = #m_formation{use_lineup = Id, all_lineups = AllLine, list = FormationList}, look_id = LookId, m_guild_skill = #m_guild_skill{break_groups = BreakGroup}}} ->
            case lists:keyfind(Id, #formation_lineup.id, AllLine) of
                #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} ->
                    Formationlev =
                        case lists:keyfind(FormationType, 1, FormationList) of
                            {_, FormationLevT, _} -> FormationLevT;
                            _ -> 1
                        end,
                    {Poss, Power1} = to_guild_partner(PosInfo, [], 0, Partners),
                    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(RoleRobot, HallowsId),
%%                    Poss = [{Pos, lists:keyfind(PartnerId, #partner.id, Partners)} || #formation_pos{pos = Pos, id = PartnerId} <- PosInfo],
                    Power = Power1,
                    HallowsRefine = hallows_lib:get_hallows_refine(RoleRobot, HallowsId),
                    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(RoleRobot, ?FORMATION_SYS_TYPE_CHAPTER),
                    Extra = [{?guild_war_role_extra_hallow_refine, HallowsRefine}, {?guild_war_role_extra_sprite_info, {SpriteLev, SpriteBreak, SpriteAttr, Sprites}}],
                    GuildWarRole = #guild_war_role{
                        id = RId,
                        name = Name,
                        lev = Lev,
                        face = FaceId,
                        formation_type = FormationType,
                        formation_lev = Formationlev,
                        defense = Poss,
                        power = Power,
                        hallows_id = HallowsId,
                        hallows_lev = HallowsLev,
                        hallows_skill_lev = HallowsSkillLev,
                        hallows_look_id = HallowsLookId,
                        hallows_all_look_ids = HallowsLookIds,
                        hallows_lucky = HallowsLucky,
                        hallows_seal = HallowsSeal,
                        extra = Extra,
                        look_id = LookId,
                        face_update_time = FaceUpdateTime,
                        face_file = FaceFile,
                        break_groups = BreakGroup
                    },
                    to_guild_war_role(Other, [GuildWarRole | L]);
                _ ->
                    ?ERR("未布阵的成员:~w", [{RId, Name}]),
                    to_guild_war_role(Other, L)
            end;
        _ ->
            ?ERR("未布阵的成员:~w", [RId]),
            to_guild_war_role(Other, L)
    end;
to_guild_war_role([RoleRobot = #role_robot{face_update_time = FaceUpdateTime, face_file = FaceFile, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak},
    id = Id, name = Name, face_id = FaceId, lev = Lev, partners = Partners, m_formation = #m_formation{use_lineup = UId, all_lineups = AllLine, list = FormationList}, look_id = LookId, m_guild_skill = #m_guild_skill{break_groups = BreakGroup}} | Other], L)  ->
    case lists:keyfind(UId, #formation_lineup.id, AllLine) of
        #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} ->
            Formationlev =
                case lists:keyfind(FormationType, 1, FormationList) of
                    {_, FormationLevT, _} -> FormationLevT;
                    _ -> 1
                end,
            {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(RoleRobot, HallowsId),
            {Poss, Power1} = to_guild_partner(PosInfo, [], 0, Partners),
%%            Poss = [{Pos, to_guild_partner(lists:keyfind(PartnerId, #partner.id, Partners))} || #formation_pos{pos = Pos, id = PartnerId} <- PosInfo],
            Power = Power1,
            HallowsRefine = hallows_lib:get_hallows_refine(RoleRobot, HallowsId),
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(RoleRobot, ?FORMATION_SYS_TYPE_CHAPTER),
            Extra = [{?guild_war_role_extra_hallow_refine, HallowsRefine}, {?guild_war_role_extra_sprite_info, {SpriteLev, SpriteBreak, SpriteAttr, Sprites}}],
            GuildWarRole = #guild_war_role{
                id = Id,
                name = Name,
                lev = Lev,
                face = FaceId,
                formation_type = FormationType,
                formation_lev = Formationlev,
                defense = Poss,
                power = Power,
                hallows_id = HallowsId,
                hallows_lev = HallowsLev,
                hallows_skill_lev = HallowsSkillLev,
                hallows_look_id = HallowsLookId,
                hallows_all_look_ids = HallowsLookIds,
                hallows_lucky = HallowsLucky,
                hallows_seal = HallowsSeal,
                extra = Extra,
                look_id = LookId,
                face_update_time = FaceUpdateTime,
                face_file = FaceFile,
                break_groups = BreakGroup
            },
            to_guild_war_role(Other, [GuildWarRole | L]);
        _ ->
            ?DEBUG("未布阵的成员:~w", [{Id, Name}]),
            to_guild_war_role(Other, L)
    end;
to_guild_war_role([#guild_member{id = RId, name = Name, face = FaceId, lev = Lev, look_id = LookId} | Other], L)  ->
    case role_robot:lookup(RId) of
        {ok, RoleRobot = #role_robot{face_update_time = FaceUpdateTime, face_file = FaceFile, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak}, partners = Partners, m_formation = #m_formation{use_lineup = Id, all_lineups = AllLine, list = FormationList}, m_guild_skill = #m_guild_skill{break_groups = BreakGroup}}} ->
            case lists:keyfind(Id, #formation_lineup.id, AllLine) of
                #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} ->
                    Formationlev =
                        case lists:keyfind(FormationType, 1, FormationList) of
                            {_, FormationLevT, _} -> FormationLevT;
                            _ -> 1
                        end,
                    {Poss, Power1} = to_guild_partner(PosInfo, [], 0, Partners),
                    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(RoleRobot, HallowsId),
%%                    Poss = [{Pos, lists:keyfind(PartnerId, #partner.id, Partners)} || #formation_pos{pos = Pos, id = PartnerId} <- PosInfo],
                    Power = Power1,
                    HallowsRefine = hallows_lib:get_hallows_refine(RoleRobot, HallowsId),
                    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(RoleRobot, ?FORMATION_SYS_TYPE_CHAPTER),
                    Extra = [{?guild_war_role_extra_hallow_refine, HallowsRefine}, {?guild_war_role_extra_sprite_info, {SpriteLev, SpriteBreak, SpriteAttr, Sprites}}],
                    GuildWarRole = #guild_war_role{
                        id = RId,
                        name = Name,
                        lev = Lev,
                        face = FaceId,
                        formation_type = FormationType,
                        formation_lev = Formationlev,
                        defense = Poss,
                        power = Power,
                        hallows_id = HallowsId,
                        hallows_lev = HallowsLev,
                        hallows_skill_lev = HallowsSkillLev,
                        hallows_look_id = HallowsLookId,
                        hallows_all_look_ids = HallowsLookIds,
                        hallows_lucky = HallowsLucky,
                        hallows_seal = HallowsSeal,
                        extra = Extra,
                        look_id = LookId,
                        face_update_time = FaceUpdateTime,
                        face_file = FaceFile,
                        break_groups = BreakGroup
                    },
                    to_guild_war_role(Other, [GuildWarRole | L]);
                _ ->
                    ?DEBUG("未布阵的成员:~w", [{RId, Name}]),
                    to_guild_war_role(Other, L)
            end;
        _ ->
            ?DEBUG("未布阵的成员:~w", [{RId, Name}]),
            to_guild_war_role(Other, L)
    end;
to_guild_war_role([Data | Other], L)  ->
    ?ERR("错误的数据:~w", [Data]),
    to_guild_war_role(Other, L).




%% @doc 推送防御塔状态变化
push_ref_status(#guild{members = Members}, Flag, Data) ->
    Fun = fun(#guild_member{id = MemId}) ->
        role:pack_send(MemId, 24206, {Flag, Data})
    end,
    [Fun(M) || M <- Members],
    ok.

%% @doc 推送防御塔状态变化
push_add_log(#guild{members = Members}) ->
    Fun = fun(#guild_member{id = MemId}) ->
        role:pack_send(MemId, 24210, {})
    end,
    [Fun(M) || M <- Members],
    ok.

%% @doc 推送公会战总星数变化
push_ref_hp(#guild{id = Gid, members = Members}) ->
    G =
    case guild_war_db:get_sign(Gid) of
        {ok, GT} -> GT;
        _ -> #guild_war_sign{}
    end,
    RanksT = guild_war_lib:get_ranks(G, 3),
    Ranks = [{Rank, Name}||{Rank, _, _, _, Name, _, _, _}<-RanksT],
    Hp =
    case guild_war_lib:get_guild_info(Gid) of
        #guild_war_sign{hp = HpT} -> HpT;
        _ -> 0
    end,
    Fun = fun(#guild_member{id = MemId}) ->
        role:pack_send(MemId, 24207, {Ranks, G, Hp})
    end,
    [Fun(M) || M <- Members],
    ok.

%% 公会战胜利将物品推入到公会宝库
guild_ward_put_into_market(Gid, Power) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            case guild_war_data:get_marketplace_reward(Power) of
                {RandRewardList, RewardList} when is_list(RewardList), is_list(RandRewardList)->
                    RewardNum = guild_war_data:get_const(treasure_item_amount),
                    %%选取宝库随机奖励
                    NewRandRewardList = util:rand_list_n(RandRewardList, 3, RewardNum),
                    %%转换格式
                    RandItemList= make_rand_item_list(NewRandRewardList, []),
                    ItemList = make_item_list(RewardList, []),
                    %%固定奖励加随机奖励
                    AllItemList = RandItemList ++ ItemList,
                    guild_marketplace:info(Pid, {put_into_market, ?guild_marketplace_board_type_system_war, ?T(""), AllItemList});
                _ ->
                    ?ERR("公会宝库物品配置错误")
            end;
        _ ->
            ?ERR("找不到公会宝库")
    end.

%%转换物品格式
make_rand_item_list([], OldItemList) ->
    OldItemList;
make_rand_item_list([{BaseId, Num, _} | Rest], OldItemList) ->
    case item:make(BaseId, 0, Num) of
        {ok, [Item]} ->
            make_rand_item_list(Rest, [{Item, Num} | OldItemList]);
        _ ->
            make_rand_item_list(Rest, OldItemList)
    end;
make_rand_item_list(_, OldItemList) ->
    OldItemList.

%%转换物品格式
make_item_list([], OldItemList) ->
    OldItemList;
make_item_list([{BaseId, Num} | Rest], OldItemList) ->
    case item:make(BaseId, 0, Num) of
        {ok, [Item]} ->
            make_item_list(Rest, [{Item, Num} | OldItemList]);
        _ ->
            make_item_list(Rest, OldItemList)
    end;
make_item_list(_, OldItemList) ->
    OldItemList.