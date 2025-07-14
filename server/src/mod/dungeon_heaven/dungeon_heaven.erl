%%----------------------------------------------------
%% 天界副本
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(dungeon_heaven).
-export([
    init_chapter/1
    ,get_unit_fight_object/4
    ,gen_fight_object/4
    ,get_formation_pos_info/2
    ,ref_dun_heaven/4
    ,get_chapter/2
    ,check_open/2
    ,calc_star_info/1
    ,check_next_open/1
]).
-include("common.hrl").
-include("role.hrl").
-include("dungeon_heaven.hrl").
-include("unit.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("personal_push.hrl").

%% @doc 章节初始化
-spec init_chapter(pos_integer()) -> #heaven_chapter{}.
init_chapter(Id) ->
    #heaven_chapter{
        id = Id
        ,chapter_awards = init_award(Id)
        ,dun_list = init_dun_list(Id)
    }.
%% 初始化章节奖励
init_award(Id) ->
    AwardList = dungeon_heaven_data:get_chapter_award_list(Id),
    [{AwardId, 0} || AwardId <- AwardList].
%% 初始化章节副本
init_dun_list(Id) ->
    DunList = dungeon_heaven_data:get_chapter_dun_list(Id),
    [to_dun_info(Id, DunId) || DunId <- DunList].
to_dun_info(ChapterId, DunId) ->
    StarInfo = [{Id, 0} || {Id, _} <- dungeon_heaven_data:get_cond_info({ChapterId, DunId})],
    #heaven_dun{
        id = DunId
        ,state = util:if_true(DunId == 1, 1, 0)
        ,star_info = StarInfo
    }.

%% @doc 获取一个章节信息
-spec get_chapter(#role{} | list(), pos_integer()) -> {false, binary()} | #heaven_chapter{}.
get_chapter(#role{m_dun_heaven = #m_dungeon_heaven{chapter_list = ChapterList}}, ChapterId) ->
    get_chapter(ChapterList, ChapterId);
get_chapter(ChapterList, 1) ->
    lists:keyfind(1, #heaven_chapter.id, ChapterList);
get_chapter(ChapterList, ChapterId) ->
    case lists:keyfind(ChapterId, #heaven_chapter.id, ChapterList) of
        Chapter = #heaven_chapter{} -> Chapter;
        _ ->
            check_open(ChapterList, ChapterId)
    end.

%% @doc 通关后计算新的章节关卡信息 返回role, 关卡更新数据 章节更新数据
-spec ref_dun_heaven(#role{}, 1|2, pos_integer(), pos_integer()) -> {#role{}, list(), list()}.
ref_dun_heaven(Role = #role{name = Name, id = Id, m_dun_heaven = MD = #m_dungeon_heaven{chapter_list = ChapterList}}, Cache, ChapterId, OrderId) ->
    case lists:keyfind(ChapterId, #heaven_chapter.id, ChapterList) of
        Chapter = #heaven_chapter{chapter_awards = ChapterAwards, star = Star, dun_list = DunList} ->
            {NewDunList, PushDunList, AddStar, StarInfo} = ref_dun_list(DunList, ChapterId, OrderId, Cache, Name, Id),
            NewStar = AddStar + Star,
            NewChapterAwards = ref_chapter_awards(ChapterAwards, NewStar, ChapterId),
            NewChapter = Chapter#heaven_chapter{chapter_awards = NewChapterAwards, star = NewStar, dun_list = NewDunList},
            NChapterList = lists:keyreplace(ChapterId, #heaven_chapter.id, ChapterList, NewChapter),
            CheckList = dungeon_heaven_data:get_chapter_check_open(ChapterId),
            case check_open(NChapterList, [ChapterId + 1 | CheckList], []) of
                AddChapters = [_|_] ->
                    NewChapterList = AddChapters ++ NChapterList,
                    NewRole = Role#role{m_dun_heaven = MD#m_dungeon_heaven{chapter_list = NewChapterList}},
                    NewRole1 = gift_trigger:fire(NewRole, heaven_chapter_pass, [{?heaven_chapter_pass, ChapterId}]),
                    {NewRole1, PushDunList, [NewChapter | AddChapters], StarInfo};
                _ ->
                    NewRole = Role#role{m_dun_heaven = MD#m_dungeon_heaven{chapter_list = NChapterList}},
                    {NewRole, PushDunList, [NewChapter], StarInfo}
            end;
        _ ->
            ?ERR("[~ts]~w神装副本通关数据异常:~w", [Role#role.name, Role#role.id, {ChapterId, OrderId}]),
            {Role, [], [], []}
    end.

%% @doc 判断当前最大章节下一章是否开启
-spec check_next_open(#role{}) -> #role{}.
check_next_open(Role = #role{m_dun_heaven = MD = #m_dungeon_heaven{chapter_list = L}}) ->
    MaxCHapterId = lists:max([Id || #heaven_chapter{id = Id} <- L]),
    case check_open(L, [MaxCHapterId + 1], []) of
        AddChapters = [_|_] ->
            NewChapterList = L ++ AddChapters,
            NewRole = Role#role{m_dun_heaven = MD#m_dungeon_heaven{chapter_list = NewChapterList}},
            NewRole;
        _ -> Role
    end.

%% 判断章节是否新激活
check_open(_ChapterList, [], L) -> L;
check_open(ChapterList, [ChapterId | CheckList], L) ->
    case check_open(ChapterList, ChapterId) of
        AddChapter = #heaven_chapter{} ->
            check_open(ChapterList, CheckList, [AddChapter | L]);
        _ ->
            check_open(ChapterList, CheckList, L)
    end.
check_open(ChapterList, ChapterId) ->
    case lists:keyfind(ChapterId, #heaven_chapter.id, ChapterList) of
        #heaven_chapter{} -> {false, <<>>};
        _ ->
            MaxChapterId = lists:max(dungeon_heaven_data:list()),
            case lists:keyfind(ChapterId - 1, #heaven_chapter.id, ChapterList) of
                _ when ChapterId > MaxChapterId -> {false, ?T("没有该章节信息")};
                #heaven_chapter{dun_list = DunList} ->
                    case [Dun ||Dun = #heaven_dun{state = State}<- DunList, State =/= ?dungeon_heaven_dun_state_finish] of
                        [] ->
                            case dungeon_heaven_data:get_chapter_cond_info(ChapterId) of
                                Conds = [_|_] ->
                                    case check_chapter_cond(ChapterList, Conds) of
                                        true -> init_chapter(ChapterId);
                                        {false, Msg} -> {false, Msg}
                                    end;
                                _ ->
                                    init_chapter(ChapterId)
                            end;
                        _ ->
                            {false, ?T("上一章节关卡全部通关后开启")}
                    end;
                _ ->
                    {false, ?T("通关上一章节开启")}
            end
    end.
%% 章节条件判断
check_chapter_cond(_ChapterList, []) -> true;
check_chapter_cond(ChapterList, [{Id, NeedStar} | Conds]) ->
    case lists:keyfind(Id, #heaven_chapter.id, ChapterList) of
        #heaven_chapter{star = Star} when Star >= NeedStar ->
            check_chapter_cond(ChapterList, Conds);
        _ ->
            {false, util:fbin(?T("第~w章通关星数达到~w后开启"), [Id, NeedStar])}
    end.

%% 挑战后计算新的章节奖励
ref_chapter_awards(ChapterAwards, Star, ChapterId) ->
    Fun = fun({Id, State}, Acc) ->
        case State == ?dungeon_heaven_award_state_none of
            true ->
                case dungeon_heaven_data:get_chapter_award_need_star({ChapterId, Id}) of
                    NeedStar when is_integer(NeedStar) andalso Star >= NeedStar ->
                        [{Id, ?dungeon_heaven_award_state_award} | Acc];
                    _ ->
                        [{Id, State} | Acc]
                end;
            _ ->
                [{Id, State} | Acc]
        end
    end,
    lists:foldl(Fun, [], ChapterAwards).
%% 挑战后计算新的关卡信息
ref_dun_list(DunList, ChapterId, OrderId, Cache, Name, Id) ->
    case lists:keyfind(OrderId, #heaven_dun.id, DunList) of
        Dun = #heaven_dun{star = Star} ->
            NewStarInfo = calc_star_info(Cache, ChapterId, OrderId),
            NewStar = length([?true || {_, ?true} <- NewStarInfo]),
            NewDun =
            case NewStar >= Star of
                true -> Dun#heaven_dun{state = ?dungeon_heaven_dun_state_finish, star = NewStar, star_info = NewStarInfo};
                _ -> Dun#heaven_dun{state = ?dungeon_heaven_dun_state_finish}
            end,
            NDunList = lists:keyreplace(OrderId, #heaven_dun.id, DunList, NewDun),
            AddStar = max(0, NewStar - Star),
            case lists:keyfind(OrderId + 1, #heaven_dun.id, DunList) of
                NextDun = #heaven_dun{state = ?dungeon_heaven_dun_state_none} ->
                    NNextDun = NextDun#heaven_dun{state = ?dungeon_heaven_dun_state_combat},
                    NewDunList = lists:keyreplace(OrderId + 1, #heaven_dun.id, NDunList, NNextDun),
                    {NewDunList, [NewDun, NNextDun], AddStar, NewStarInfo};
                _ ->
                    {NDunList, [NewDun], AddStar, NewStarInfo}
            end;
        _ ->
            ?ERR("[~ts]~w神装副本通关数据异常:~w", [Name, Id, {ChapterId, OrderId}]),
            {DunList, [], 0, []}
    end.

%% @doc 计算当前星数完成情况（战斗进程调用）
-spec calc_star_info(#combat{}) -> #m_dungeon_heaven{}.
calc_star_info(Combat = #combat{type = ?COMBAT_TYPE_DIAL_DUN_HEAVEN, on_role_combat_end = OnRoleCombatEnd}) ->
    case OnRoleCombatEnd of
        {_, _, [{_, _Flag, _UnitIds, _Round, ARound, _BRound, ChapterId, OrderId, FormationType, PosInfo, _StarInfo}]} ->
            HpInfo = [{Pos, Hp, HpMax} || #{pos := Pos, hp := Hp, hp_max := HpMax} <- combat_statistics:get_stat_info(?COMBAT_GROUP_A)],
            ?DEBUG("战斗血量:~w", [HpInfo]),
            Cache = #{
                result => ?COMBAT_RESULT_LOSE
                ,pos_info => PosInfo
                ,order => [Combat#combat.round]
                ,formation_type => [FormationType]
                ,a_hp_info => [HpInfo]
                ,a_round => ARound
            },
            calc_star_info(Cache, ChapterId, OrderId);
        _ ->
            []
    end;
calc_star_info(_Combat) -> [].
calc_star_info(Cache, ChapterId, OrderId) ->
    case dungeon_heaven_data:get_cond_info({ChapterId, OrderId}) of
        CondInfosT = [_|_] ->
            CondInfos = [{Id, dungeon_heaven_data:get_cond(CondId)} || {Id, CondId} <- CondInfosT],
            check_cond(CondInfos, [], Cache);
        _ -> []
    end.

%% 星数条件检查
check_cond([], StarInfo, _Cache) -> StarInfo;
check_cond([{Id, Cond} | CondInfos], StarInfo, Cache) ->
    case check_cond(Cond, Cache) of
        true -> check_cond(CondInfos, [{Id, ?true} | StarInfo], Cache);
        _ -> check_cond(CondInfos, [{Id, ?false} | StarInfo], Cache)
    end.
check_cond([], _Cache) -> true;
check_cond([{combat_result,Comp, NeedResult} | Other], Cache = #{result := Result}) ->
    case comp(Comp, Result, NeedResult) of
        true -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([{{combat_camp_type, CampType}, Comp, NeedNum} | Other], Cache = #{pos_info := AttkLists}) ->
    AttkList = lists:flatten(AttkLists),
    Num = length([T || #fight_object{camp_type = T}<- AttkList, T == CampType]),
    case comp(Comp, Num, NeedNum) of
        true -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([{{career_type, Career}, Comp, NeedNum} | Other], Cache = #{pos_info := AttkLists}) ->
    AttkList = lists:flatten(AttkLists),
    Num = length([T || #fight_object{career = T}<- AttkList, T == Career]),
    case comp(Comp, Num, NeedNum) of
        true -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([{formation_type, Comp, FormationType} | Other], Cache = #{formation_type := FormationTypes}) ->
    case [Type || Type <- FormationTypes, comp(Comp, Type, FormationType)] of
        [_|_] -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([{attk_hp_per, Comp, NeedNum} | Other], Cache = #{a_hp_info := HpLists, result := Result}) ->
    HpList = lists:flatten(HpLists),
    case [Pos || {Pos, Hp, HpMax} <- HpList, Hp >0 andalso  not comp(Comp, trunc(Hp / HpMax * ?BASE_DATA), NeedNum)] of
        [] when Result == ?COMBAT_RESULT_WIN -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([{dead_num, Comp, NeedNum} | Other], Cache = #{a_hp_info := HpLists, a_round := ARound}) ->
    HpList = lists:flatten(HpLists),
    Num = length([Pos || {Pos, Hp, _}<- HpList, Hp == 0]),
    ?DEBUG("战斗血量:~w", [{Num, ARound, HpList}]),
    case comp(Comp, Num, NeedNum) andalso ARound == 1 of
        true -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([{combat_order,Comp, Val} | Other], Cache = #{order := Orders}) -> %% 回合数判断 计算多场战斗总回合数
    Order = lists:sum(Orders),
    case comp(Comp, Order, Val) of
        true -> check_cond(Other, Cache);
        _ -> false
    end;
check_cond([Cond | _], _Cache) ->
    ?ERR("存在未被处理的星级条件:~w", [Cond]),
    false.
%% 执行比较
comp('>=', Val, TargetVal) -> Val >= TargetVal;
comp('==', Val, TargetVal) -> Val == TargetVal;
comp('=<', Val, TargetVal) -> Val =< TargetVal.

%%%% @doc 获取进攻阵容
%%get_formation(Role) -> [].
%%
%%%% @doc 设置阵法
%%set_formation() -> [].
%%
%% @doc 获取配置怪战斗数据
get_unit_fight_object(#role{lev = Lev}, UnitIds, Round, StatInfo) ->
    case list_util:nth(UnitIds, Round) of
        undefined -> {false, util:fbin(?T("没有该回合配置数据:~w"), [{Round, UnitIds}])};
        UnitId ->
            case unit_data:get(UnitId) of
                #unit_data{formation = {BFormationType, _BFormationLev}, name = TarName} ->
                    case unit_monster:gen_fight_objects(Lev, UnitId) of
                        [DefendListT | _] ->
                            DefendList = add_star_info(StatInfo, DefendListT),
                            {TarName, BFormationType, DefendList};
                        _ ->
                            {false, ?T("怪物配置有问题")}
                    end;
                _ ->
                    {false, ?T("怪物不存在")}
            end
    end.

%% @doc 转换战斗数据
-spec gen_fight_object(#role{}, pos_integer(), list(), pos_integer()) -> {false, binary()} | {pos_integer(), list()}.
gen_fight_object(Role, Round, StatInfo, Flag) ->
    FormationType = util:if_true(Flag == ?true, ?dungeon_heaven_dun_formation_type_2, ?dungeon_heaven_dun_formation_type_1),
    {ok, _, PushFormations} = dungeon_heaven_lib:get_formation_sys(Role, FormationType),
    case lists:keyfind(Round, 1, PushFormations) of
        {Round, FormationId, PosInfo, HallowsId} ->
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationId),
            AttackList0 = combat_lib:gen_fight_objects(Role, FightPos),
            AttackList1 = add_star_info(StatInfo, AttackList0),
            SpriteFormationType = util:if_true(Flag == ?true, ?FORMATION_SYS_TYPE_DUNGEON_HEAVEN_BOSS, ?FORMATION_SYS_TYPE_DUNGEON_HEAVEN),
            AttackList = sprite_tree:gen_fight_object_type(Role, SpriteFormationType, Round) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AttackList1,
            {FormationId, AttackList};
        _ ->
            {false, ?T("没有该队伍")}
    end.

%% @doc 获取上阵英雄信息  用于计算星数任务
-spec get_formation_pos_info(#role{}, pos_integer()) -> list().
get_formation_pos_info(Role, Flag) ->
    FormationType = util:if_true(Flag == ?true, ?dungeon_heaven_dun_formation_type_2, ?dungeon_heaven_dun_formation_type_1),
    {ok, _, PushFormations} = dungeon_heaven_lib:get_formation_sys(Role, FormationType),
    Fun = fun({_Round, Formation, PosInfo, _HallowsId}, Acc) ->
        FightPos = formation_lib:gen_fight_pos(PosInfo, Formation),
        AttackList0 = combat_lib:gen_fight_objects(Role, FightPos),
        AttackList0 ++ Acc
    end,
    lists:foldl(Fun, [], PushFormations).

%% 合并上一轮战斗数据
add_star_info([], DefendList) -> DefendList;
%%add_star_info([#{object_id := PId, hp := Hp, hp_max := HpMax, buff_list := BuffListT} | T], DefendList) ->
add_star_info([#{object_id := PId, hp := Hp, hp_max := HpMax} | T], DefendList) ->
%%    OldCombatRound = util:get(dungeon_heaven_combat_round, 1),
%%    BuffList = [Buff#combat_buff{end_round = max(1, EndRound - OldCombatRound), wave = 1} || Buff = #combat_buff{end_round = EndRound} <- BuffListT],
    Fun = fun(FO = #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}) ->
        {true, FO};
        (FO = #fight_object{object_type = ?FIGHT_TYPE_SPRITE}) ->
            {true, FO};
        (FO = #fight_object{object_id = Id, hp_max = HpMax2}) ->
            case PId == Id of
                true ->
%%                    {true, FO#fight_object{hp = round(Hp * HpMax2 / HpMax), buff_list = BuffList}};
                    {true, FO#fight_object{hp = round(Hp * HpMax2 / HpMax)}};
                _ ->
                    {true, FO}
            end
          end,
    NDefendList = lists:filtermap(Fun, DefendList),
    add_star_info(T, NDefendList).