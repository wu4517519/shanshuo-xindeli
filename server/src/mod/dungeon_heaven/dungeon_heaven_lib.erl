%%----------------------------------------------------
%% 天界副本
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(dungeon_heaven_lib).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,get_all_chapter_info/1
    ,get_chapter_info/2
    ,get_chapter_ward/3
    ,get_max_dun_id/1
    ,buy_count/1
    ,auto_combat/3
    ,combat/3
    ,do_combat2/1
    ,combat_over/4

    ,check_dun_finish/2

    ,get_formation_sys/2
    ,set_formation_sys/3

    ,is_perfect_over/2
]).
-export([
    gm_open_full_star/4
]).
-include("common.hrl").
-include("role.hrl").
-include("dungeon_heaven.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("combat.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("formation.hrl").
-include("hallows.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% gm指令:神装副本3星通关
gm_open_full_star(Role = #role{m_dun_heaven = MD}, Star, ChapterId, OrderId) ->
    NewL = gm_do_open(1, ChapterId, OrderId, [], Star),
    NewRole = Role#role{m_dun_heaven = MD#m_dungeon_heaven{chapter_list = NewL}},
    {ok, NewRole}.
gm_do_open(ChapterIdT, ChapterId, _OrderId, NewL, _S) when ChapterIdT > ChapterId + 1 -> NewL;
gm_do_open(ChapterIdT, ChapterId, _OrderId, NewL, _S) when ChapterIdT == ChapterId + 1 ->
    case dungeon_heaven:check_open(NewL, ChapterIdT) of
        AddChapter = #heaven_chapter{} ->
            [AddChapter | NewL];
        _ ->
            NewL
    end;
gm_do_open(ChapterIdT, ChapterId, OrderId, NewL, 3) ->
    CP = #heaven_chapter{dun_list = DunList} = dungeon_heaven:init_chapter(ChapterIdT),
    Fun = fun(Dun = #heaven_dun{id = IdT}, {Acc, Acc2}) ->
        if
            ChapterIdT =/= ChapterId ->
                {[#heaven_dun{id = IdT, state = ?dungeon_heaven_dun_state_finish, star = 3, star_info = [{1,1}, {2,1}, {3,1}]} | Acc], Acc2 + 3};
            IdT == OrderId + 1 -> {[#heaven_dun{id = IdT, state = ?dungeon_heaven_dun_state_combat} | Acc], Acc2};
            IdT =< OrderId -> {[#heaven_dun{id = IdT, state = ?dungeon_heaven_dun_state_finish, star = 3, star_info = [{1,1}, {2,1}, {3,1}]} | Acc], Acc2 + 3};
            true -> {[Dun | Acc], Acc2}
        end
    end,
    {NewDunList, NewStar} = lists:foldl(Fun, {[], 0}, DunList),
    ChapterAward = [{AwardId, 1} || AwardId <- dungeon_heaven_data:get_chapter_award_list(ChapterId)],
    NewChapter = CP#heaven_chapter{dun_list = NewDunList, star = NewStar, chapter_awards = ChapterAward},
    gm_do_open(ChapterIdT + 1, ChapterId, OrderId, [NewChapter | NewL], 3);
gm_do_open(ChapterIdT, ChapterId, OrderId, NewL, 1) ->
    CP = #heaven_chapter{dun_list = DunList} = dungeon_heaven:init_chapter(ChapterIdT),
    Fun = fun(Dun = #heaven_dun{id = IdT}, {Acc, Acc2}) ->
        Fun2 = fun({IdTemp, CondId}, AccT) ->
            case CondId == 1001 of
                true -> [{IdTemp, ?true} | AccT];
                _ -> [{IdTemp, ?false} | AccT]
            end
               end,
        StarInfo = lists:foldl(Fun2, [], dungeon_heaven_data:get_cond_info({ChapterId, IdT})),
        if
            ChapterIdT =/= ChapterId ->
                {[#heaven_dun{id = IdT, state = ?dungeon_heaven_dun_state_finish, star = 1, star_info = StarInfo} | Acc], Acc2 + 1};
            IdT == OrderId + 1 -> {[#heaven_dun{id = IdT, state = ?dungeon_heaven_dun_state_combat} | Acc], Acc2};
            IdT =< OrderId -> {[#heaven_dun{id = IdT, state = ?dungeon_heaven_dun_state_finish, star = 1, star_info = StarInfo} | Acc], Acc2 + 1};
            true -> {[Dun | Acc], Acc2}
        end
    end,
    {NewDunList, NewStar} = lists:foldl(Fun, {[], 0}, DunList),
    ChapterAward = [{AwardId, 0} || AwardId <- dungeon_heaven_data:get_chapter_award_list(ChapterId)],
    NewChapter = CP#heaven_chapter{dun_list = NewDunList, star = NewStar, chapter_awards = ChapterAward},
    gm_do_open(ChapterIdT + 1, ChapterId, OrderId, [NewChapter | NewL], 1).

%% @doc 初始化
init() ->
    #m_dungeon_heaven{
        count = dungeon_heaven_data:get_constant(refresh_number),
        chapter_list = [dungeon_heaven:init_chapter(1)]
    }.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_dun_heaven = DunHeaven}) ->
    NewDunHeaven = DunHeaven#m_dungeon_heaven{
        count = dungeon_heaven_data:get_constant(refresh_number),
        buy_count = 0
    },
    NRole = Role#role{m_dun_heaven = NewDunHeaven},
    get_all_chapter_info(NRole),
    holy_eqm_lottery:push_base(NRole),
    {ok, NRole}.

%% @doc 登陆
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{max_power = MaxPower, m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}) ->
    NewRole = dungeon_heaven:check_next_open(Role),
    case check_open(Role) of
        ok ->
            case var:get_var(NewRole, day, ?var_day_log_dungeon_heaven_login, ?false) of
                ?false ->
                    log:save(join, {NewRole, ?LS("天界副本"), ?LS("天界副本可参与玩家"), 1, MaxPower}),
                    NewRole1 = var:set_var(NewRole, day, ?var_day_log_dungeon_heaven_login, ?true),
                    {ok, NewRole1};
                _ ->
                    {ok, NewRole}
            end;
        _ ->
            {ok, NewRole}
    end.

%% @doc 获取最大通关关卡id
-spec get_max_dun_id(#role{} | list()) -> pos_integer().
get_max_dun_id(#role{m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}) ->
    get_max_dun_id(L);
get_max_dun_id(L) ->
    Fun = fun(#heaven_chapter{id = Id, dun_list = DunList}, Acc1) ->
        MaxDunId = case [IdTemp || #heaven_dun{id = IdTemp, state = Status} <- DunList, Status == ?dungeon_heaven_dun_state_finish] of
                       Temp = [_|_] ->
                           OrderId = lists:max(Temp),
                           dungeon_heaven_data:get_dun_id({Id, OrderId});
                       _ -> 0
                   end,
        max(MaxDunId, Acc1)
    end,
    lists:foldl(Fun, 0, L).

%% @doc 获取章节信息
-spec get_all_chapter_info(#role{}) -> ok.
get_all_chapter_info(Role = #role{m_dun_heaven = #m_dungeon_heaven{count = Count, buy_count = BuyCount, chapter_list = L}}) ->
    case check_open(Role) of
        {false, Msg} ->
%%            notice:alert(Msg),
            ok;
        _ ->
            {MaxDunId, PushInfo} = chapter_push_info(L),
            sys_conn:pack_send(25200, {Count, BuyCount, MaxDunId, PushInfo})
    end.

%% 推送章节数据变更
chapter_push_info(L) ->
    Fun = fun(#heaven_chapter{id = Id, star = AllStar, chapter_awards = Awards, dun_list = DunList}, {Acc1, Acc}) ->
        IsFinish = case [D || D = #heaven_dun{state = Status} <- DunList, Status =/= ?dungeon_heaven_dun_state_finish] of
                       [] ->
                           util:if_true(AllStar >= length(DunList) * 3, 2, ?true);
                       _ -> ?false
                   end,
        AllStar = lists:sum([Star || #heaven_dun{star = Star} <- DunList]),
        MaxDunId = case [IdTemp || #heaven_dun{id = IdTemp, state = Status} <- DunList, Status == ?dungeon_heaven_dun_state_finish] of
                       Temp = [_|_] ->
                           OrderId = lists:max(Temp),
                           dungeon_heaven_data:get_dun_id({Id, OrderId});
                       _ -> 0
                   end,
        {max(MaxDunId, Acc1), [{Id, AllStar, Awards, IsFinish} | Acc]}
    end,
    lists:foldl(Fun, {0, []}, L).

%% @doc 判断章节副本是否已通关
-spec check_dun_finish(#role{}, pos_integer() | term()) -> true | false.
check_dun_finish(#role{m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}, {ChapterId, OrderId}) ->
    case lists:keyfind(ChapterId, #heaven_chapter.id, L) of
        #heaven_chapter{dun_list = DunList} ->
            case lists:keyfind(OrderId, #heaven_dun.id, DunList) of
                #heaven_dun{state = ?dungeon_heaven_dun_state_finish} ->
                    true;
                _ -> false
            end;
        _ -> false
    end;
check_dun_finish(Role, DunId) ->
    case dungeon_heaven_data:get_chapter_by_dun_id(DunId) of
        {ChapterId, OrderId} ->
            check_dun_finish(Role, {ChapterId, OrderId});
        _ -> false
    end.


%% @doc 章节副本信息
-spec get_chapter_info(#role{}, pos_integer()) -> ok.
get_chapter_info(Role = #role{m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}, ChapterId) ->
    case check_open(Role) of
        {false, Msg} ->
            notice:alert(Msg),
            ok;
        _ ->
            case lists:keyfind(ChapterId, #heaven_chapter.id, L) of
                #heaven_chapter{dun_list = DunList} ->
                    AllStar = lists:sum([Star || #heaven_dun{star = Star} <- DunList]),
                    sys_conn:pack_send(25201, {ChapterId, AllStar, DunList});
                _ ->
                    notice:alert(?T("章节未开启")),
                    ok
            end
    end.

%% @doc 判断前X章是否完美通关
-spec is_perfect_over(#role{}, pos_integer()) -> true | false.
is_perfect_over(#role{m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}, Target) ->
    case lists:keyfind(Target, #heaven_chapter.id, L) of
        #heaven_chapter{} ->
            [Star || #heaven_chapter{star = Star, id = Id} <- L, Id =< Target andalso Star < 30] == [];
        _ -> false
    end.

%% @doc 领取章节奖励
-spec get_chapter_ward(#role{}, pos_integer(), pos_integer()) -> {false, binary(), pos_integer(), pos_integer()} | {ok, #role{}, pos_integer(), pos_integer()}.
get_chapter_ward(Role = #role{m_dun_heaven =  MD = #m_dungeon_heaven{chapter_list = L}}, ChapterId, AwardId) ->
    case lists:keyfind(ChapterId, #heaven_chapter.id, L) of
        Chapter = #heaven_chapter{chapter_awards = Awards} ->
            case lists:keyfind(AwardId, 1, Awards) of
                {_, ?dungeon_heaven_award_state_none} -> {false, ?T("奖励未达成"), Awards};
                {_, ?dungeon_heaven_award_state_finish} -> {false, ?T("奖励以领取"), Awards};
                {_, ?dungeon_heaven_award_state_award} ->
                    Item = dungeon_heaven_data:get_chapter_award({ChapterId, AwardId}),
                    Gain = format:val_to_gain(Item, dungeon_heaven_get_chapter_ward),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("神装副本领取章节奖励"), util:fbin("章节id:~w 奖励id:~w", [ChapterId, AwardId])),
                            NewAwards = lists:keyreplace(AwardId, 1, Awards, {AwardId, ?dungeon_heaven_award_state_finish}),
                            NewChapter = Chapter#heaven_chapter{chapter_awards = NewAwards},
                            NewL = lists:keyreplace(ChapterId, #heaven_chapter.id, L, NewChapter),
                            NewRole = NRole#role{m_dun_heaven = MD#m_dungeon_heaven{chapter_list = NewL}},
                            {ok, NewRole, NewAwards};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg, Awards};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg, Awards}
                    end;
                _ ->
                    {false, ?T("没有该奖励"), Awards}
            end;
        _ ->
            {false, ?T("参数错误"), []}
    end.

%% @doc 购买挑战次数
-spec buy_count(#role{}) -> {false, binary(), pos_integer(), pos_integer()} | {ok, #role{}, pos_integer(), pos_integer()}.
buy_count(Role = #role{m_vip = #m_vip{lev = VipLev}, m_dun_heaven =  MD = #m_dungeon_heaven{count = Count, buy_count = BuyCount}}) ->
    MaxCount = dungeon_heaven_data:get_constant(refresh_number),
    case dungeon_heaven_data:get_buy_count_info(BuyCount + 1) of
        _ when Count >= MaxCount -> {false, ?T("挑战次数已达上限"), Count, BuyCount};
        {LimitVipLev, ExpendNum} when VipLev >= LimitVipLev ->
            Loss = format:val_to_loss([{?assets_gold, ExpendNum}], dungeon_heaven_buy_count),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?LS("神装副本购买次数"), util:fbin("当前次数:~w,当前已购买次数:~w", [Count, BuyCount])),
                    NCount = Count + 1,
                    NBuyCount = BuyCount + 1,
                    NewRole = NRole#role{m_dun_heaven = MD#m_dungeon_heaven{count = NCount, buy_count = NBuyCount}},
                    {ok, NewRole, NCount, NBuyCount};
                {false, #loss{msg = Msg}} ->
                    {false, Msg, Count, BuyCount}
            end;
        {LimitVipLev, _ExpendNum} ->
            {false, util:fbin(?T("VIP~w才能购买"), [LimitVipLev]), Count, BuyCount};
        _ ->
            {false, ?T("购买次数已用完"), Count, BuyCount}
    end.

%% @doc 请求阵法类型
-spec get_formation_sys(#role{}, pos_integer()) -> {ok, #role{}, list()}.
get_formation_sys(Role = #role{m_dun_heaven = MD = #m_dungeon_heaven{formations = Defens}}, Type) ->
    case lists:keyfind(Type, 1, Defens) of
        {_, Formations} ->
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            case [1 || E <- PushFormations, element(3, E) =/= []] of
                [_ | _] ->
                    {ok, Role, PushFormations};
                _ ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
                    Formations1 = [{1, FormationType, PosInfo, HallowsId}],
                    NewDefens = lists:keystore(Type, 1, Defens, {Type, Formations1}),
                    NewMD = MD#m_dungeon_heaven{formations = NewDefens},
                    PushFormations1 = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations1],
                    {ok, Role#role{m_dun_heaven = NewMD}, PushFormations1}
            end;
        _ when Type == ?dungeon_heaven_dun_formation_type_1 ->
            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
            Formations = [{1, FormationType, PosInfo, HallowsId}],
            NewDefens = lists:keystore(Type, 1, Defens, {Type, Formations}),
            NewMD = MD#m_dungeon_heaven{formations = NewDefens},
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            {ok, Role#role{m_dun_heaven = NewMD}, PushFormations};
        _ ->
            {ok, Role2 = #role{m_dun_heaven = MD2 = #m_dungeon_heaven{formations = Defens2}}, Formations} = get_formation_sys(Role, ?dungeon_heaven_dun_formation_type_1),
            NewDefens = lists:keystore(Type, 1, Defens2, {Type, Formations}),
            NewMD = MD2#m_dungeon_heaven{formations = NewDefens},
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            {ok, Role2#role{m_dun_heaven = NewMD}, PushFormations}
    end.

%% @doc 设置阵法类型
-spec set_formation_sys(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
set_formation_sys(Role = #role{m_dun_heaven = MD = #m_dungeon_heaven{formations = Defens}}, Type, Formations) ->
    case check_can_set(Role, Type, Formations) of
        {false, Msg} ->
            {false, Msg};
        {ok, NFormations} ->
            NewDefens = lists:keystore(Type, 1, Defens, {Type, NFormations}),
            NewArenaElite = MD#m_dungeon_heaven{formations = NewDefens},
            NewRole = Role#role{m_dun_heaven = NewArenaElite},
            {ok, NewRole}
    end.

check_can_set(_, _, []) -> {false, ?T("至少需要布置一个英雄")};
check_can_set(Role = #role{}, ?dungeon_heaven_dun_formation_type_1, [{Order, FormationType, PosInfo, HallowsId}]) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, NewPosInfo} ->
            {ok, [{Order, FormationType, NewPosInfo, HallowsId}]}
    end;
check_can_set(_Role, ?dungeon_heaven_dun_formation_type_1, Formations) when length(Formations) > 1 -> {false, ?T("普通关卡最多布置1个队伍")};
check_can_set(_Role, ?dungeon_heaven_dun_formation_type_2, Formations) when length(Formations) > 2 -> {false, ?T("boss关最多布置2个队伍")};
check_can_set(Role, ?dungeon_heaven_dun_formation_type_2, Formations) ->
%%    LimitHallowsId = arena_elite_data:get_constant(second_team_open_condition),
    case lists:keyfind(2, 1, Formations) of
        {_Order, _FormationType, [_|_], _HallowsId} ->
%%            case hallows_look:get_look(Role, LimitHallowsId) of
%%                #hallows_looks{} ->
                    case check_formations(Role, Formations, [], 0) of
                        {false, Msg} ->
                            {false, Msg};
                        {ok, NFormations} ->
                            {ok, NFormations}
                    end;
%%                _ ->
%%                    {false, ?T("解锁指定神器幻化外观才可开启该编队的使用")}
%%            end;
        _ ->
            case check_formations(Role, Formations, [], 0) of
                {false, Msg} ->
                    {false, Msg};
                {ok, NFormations} ->
                    {ok, NFormations}
            end
    end.
check_formations(#role{}, [], L, _MaxPower) ->
    case [{Order, FormationType, NewPosInfo, HallowsId} || {Order, FormationType, NewPosInfo, HallowsId} <- L, NewPosInfo =/= []] of
        [] -> {false, ?T("至少需要上阵一个英雄")};
        _ -> {ok, L}
    end;
check_formations(Role, [{Order, FormationType, PosInfo, HallowsId}|Formations], L, MaxPower) ->
    case lists:keymember(HallowsId, 4, L)  of
        true when HallowsId =/= 0 -> {false, ?T("不同队伍不能共用同一神器")};
        _ ->
            AllPos = lists:flatten([NPosInfo || {_, _, NPosInfo, _} <- L]),
            case check_pos_info(PosInfo, AllPos) of
                {false, Msg} -> {false, Msg};
                _ ->
                    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
                        {false, Reason} ->
                            {false, Reason};
                        {ok, NewPosInfo} ->
                            Power = partner_lib:get_power(Role, [PId || #formation_pos{id = PId} <- NewPosInfo]),
                            check_formations(Role, Formations, [{Order, FormationType, NewPosInfo, HallowsId}|L], max(Power, MaxPower))
                    end
            end
    end.
check_pos_info([], _AllPos) -> ok;
check_pos_info([{_Pos, Id} | PosInfo], AllPos) ->
    case lists:keymember(Id, #formation_pos.id, AllPos) of
        true -> {false, ?T("同一伙伴不能在多个队伍上阵")};
        _ ->
            check_pos_info(PosInfo, AllPos)
    end.

%% @doc 扫荡关卡
-spec auto_combat(#role{}, pos_integer(), pos_integer()) -> {false, binary(), pos_integer()} | {ok, #role{}, pos_integer()}.
auto_combat(Role = #role{m_dun_heaven =  MD = #m_dungeon_heaven{count = Count, chapter_list = L}}, ChapterId, OrderId) ->
    case lists:keyfind(ChapterId, #heaven_chapter.id, L) of
        _ when Count =< 0 ->
            {false, ?T("挑战次数不足"), Count};
        #heaven_chapter{dun_list = DunList} ->
            case lists:keyfind(OrderId, #heaven_dun.id, DunList) of
                #heaven_dun{star = Star} when Star >= 3 ->
                    {Award1, Drops} = dungeon_heaven_data:get_award({ChapterId, OrderId}),
                    Items1 =
                        case drop_lib:common_drop(Role, Drops) of
                            [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
                            _ -> []
                        end,
                    Award = item_lib:merge(Award1, Items1),
                    Gain = format:val_to_gain(Award, dungeon_heaven_auto_combat),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("神装副本扫荡关卡"), util:fbin("章节id:~w关卡序号:~w当前次数:~w", [ChapterId, OrderId, Count])),
                            NCount = Count - 1,
                            NewRole = NRole#role{m_dun_heaven = MD#m_dungeon_heaven{count = NCount}},
                            NewRole1 = role_trigger:fire([#evt_dun_heaven_win{}], NewRole),
                            log:save(join, {NewRole1, ?LS("功能玩法"), ?LS("神装副本")}),
                            {ok, NewRole1, NCount};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg, Count}
                    end;
                _ ->
                    {false, ?T("3星通关后才能扫荡"), Count}
            end;
        _ ->
            {false, ?T("参数错误"), Count}
    end.

%% @doc 战斗结束处理
-spec combat(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
combat(Role = #role{max_power = MaxPower, m_dun_heaven =  MD = #m_dungeon_heaven{count = Count}}, ChapterId, OrderId) ->
    case check_can_combat(Role, ChapterId, OrderId) of
        {false, Msg} -> {false, Msg};
        {ok, UnitIds, Flag, StarInfo} ->
            Type = dungeon_heaven_data:is_boss({ChapterId, OrderId}),
            PosInfo = dungeon_heaven:get_formation_pos_info(Role, Type),

            case do_combat(Role, Type, Flag, UnitIds, 1, 1, 1, [], [], ChapterId, OrderId, PosInfo, StarInfo, combat_over) of
                {false, Reason} ->
                    {false, Reason};
                {ok, _ComPid} ->
                    NewRole = Role#role{m_dun_heaven = MD#m_dungeon_heaven{count = Count - 1}},
                    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("神装副本")}),
                    log:save(join, {NewRole, ?LS("天界副本"), util:fbin("~w-~w参与", [ChapterId, OrderId]), 1, MaxPower}),
                    log:save(task, {Role, 0, ChapterId * 100 + OrderId, util:fbin(?T("天界副本-~w-~w"), [ChapterId, OrderId]), 90, ?LS("天界副本"), ?LS("战斗开始")}),
                    {ok, NewRole}
            end
    end.
do_combat2(Role) ->
    case erase(dungeon_heaven_do_combat_timer) of
        undefined -> skip;
        Timer -> erlang:cancel_timer(Timer)
    end,
    case erase(dungeon_heaven_do_combat_arge) of
        {Type, Flag, UnitIds, Round, ARound, BRound,  AStatInfo, BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType} ->
            case do_combat(Role, Type, Flag, UnitIds, Round, ARound, BRound,  AStatInfo, BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType) of
                {ok, NRole} ->
                    {ok, NRole};
                _ERR ->
                    ?ERR("[~ts]进战斗失败~w", [Role#role.name, _ERR]),
                    ok
            end;
        _Err ->
            ok
    end.
do_combat(RoleT = #role{combat_type_list = CombatTypeList}, Type, Flag, UnitIds, Round, ARound, BRound,  AStatInfo, BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType) ->
    CombatType = ?COMBAT_TYPE_DIAL_DUN_HEAVEN,
    Role = util:if_true(Round == 1, RoleT, RoleT#role{combat_pid = 0, combat_type_list = lists:keydelete(CombatType, 1, CombatTypeList)}),
    case dungeon_heaven:get_unit_fight_object(Role, UnitIds, BRound, BStatInfo) of
        {false, Msg} ->
            ?ERR("神装副本进战斗失败:~w", [{ChapterId, OrderId, ARound, BRound, Msg}]),
            case Round == 1 of
                true -> {false, Msg};
                _ ->
                    do_combat_over(Role, Flag, ChapterId, OrderId, PosInfo, EndType)
            end;
        {TarName, BFormationType, DefendList} ->
            case dungeon_heaven:gen_fight_object(Role, ARound, AStatInfo, Type) of
                {false, Msg} ->
                    ?ERR("神装副本进战斗失败:~w", [{ChapterId, OrderId, ARound, BRound, Msg}]),
                    case Round == 1 of
                        true -> {false, Msg};
                        _ ->
                            do_combat_over(Role, Flag, ChapterId, OrderId, PosInfo, EndType)
                    end;
                {FormationType, []} when Type == ?true andalso ARound == 1 ->
                    {WinCount, LoseCount} = util:get(dungeon_heaven_win_count, {0, 0}),
                    put(dungeon_heaven_win_count, {WinCount, LoseCount + 1}),
                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType);
                {FormationType, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}]} when Type == ?true andalso ARound == 1 ->
                    {WinCount, LoseCount} = util:get(dungeon_heaven_win_count, {0, 0}),
                    put(dungeon_heaven_win_count, {WinCount, LoseCount + 1}),
                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType);
                {FormationType, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}]} when Type == ?true andalso ARound == 1 ->
                    {WinCount, LoseCount} = util:get(dungeon_heaven_win_count, {0, 0}),
                    put(dungeon_heaven_win_count, {WinCount, LoseCount + 1}),
                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType);
                {FormationType, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}]} when Type == ?true andalso ARound == 1 ->
                    {WinCount, LoseCount} = util:get(dungeon_heaven_win_count, {0, 0}),
                    put(dungeon_heaven_win_count, {WinCount, LoseCount + 1}),
                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType);
                {FormationType, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}]} when Type == ?true andalso ARound == 1 ->
                    {WinCount, LoseCount} = util:get(dungeon_heaven_win_count, {0, 0}),
                    put(dungeon_heaven_win_count, {WinCount, LoseCount + 1}),
                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType);
                {FormationType, AtkGroup} ->
                    %% 客户端字段:星数任务完成情况
                    Star1 = list_util:keyfind(1, StarInfo, 0),
                    Star2 = list_util:keyfind(2, StarInfo, 0),
                    Star3 = list_util:keyfind(3, StarInfo, 0),
                    %% 客户端字段:能否跳过1队战斗 (0不能  1:能)
                    Flag2 = case Type == ?true andalso ARound == 1 of
                                true ->
                                    case dungeon_heaven:gen_fight_object(Role, ARound + 1, [], Type) of
                                        {false, _} -> ?false;
                                        {_, []} -> ?false;
                                        {_, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}]} -> ?false;
                                        {_, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}]} -> ?false;
                                        {_, [#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}]} -> ?false;
                                        {_, [#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}]} -> ?false;
                                        _ -> ?true
                                    end;
                                _ -> ?false
                            end,

                    {ok, CRole0} = role_convert:do(combat_role, Role),
                    CRole = CRole0#combat_role{conn_pid = 0, group = ?COMBAT_GROUP_A, is_auto = true, is_offline = true, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false},
                    Args = #{
                        on_role_combat_end => {?MODULE, combat_over, [{Type, Flag, UnitIds, Round, ARound, BRound, ChapterId, OrderId, FormationType, PosInfo, StarInfo}]}
                        ,ext_args => [{cli_ext_args, [ChapterId, OrderId, Star1, Star2, Star3, Flag, Type, ARound, Flag2]}, {is_show_panel, false}]
                        ,formation => [{?COMBAT_GROUP_A, FormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}]
                        ,target_role_name => TarName, combat_role => CRole
                    },
                    put('is_multiple_combat', ?true),
                    case combat_lib:start_combat(Role, CombatType, AtkGroup, [DefendList], Args) of
                        {ok, _CombatPid} ->
                            ?DEBUG("do_combat==~ts====~w ~w", [Role#role.name, Round, CombatType]),
                            {ok, Role};
                        {false, Err} ->
                            ?ERR("神装副本进战斗失败:~w", [{ChapterId, OrderId, ARound, BRound, Err}]),
                            case Round == 1 of
                                true ->
                                    erase('is_multiple_combat'),
                                    {false, Err};
                                _ ->
                                    do_combat_over(Role, Flag, ChapterId, OrderId, PosInfo, EndType)
                            end
                    end
            end
    end.
%% 进入下一场战斗
do_next_combat(Role = #role{pid = Pid, ui_combat_type = UiCombatType}, Arg = {Type, Flag, UnitIds, Round, ARound, BRound,  AStatInfo, BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType}) ->
    case UiCombatType == ?COMBAT_TYPE_DIAL_DUN_HEAVEN of
        true ->
            put(dungeon_heaven_do_combat_arge, Arg),
            sys_conn:pack_send(25216, {?COMBAT_TYPE_DIAL_DUN_HEAVEN, ?true}),
            role:apply(async, Pid, {dungeon_heaven_lib, do_combat2, []}),
%%            put(dungeon_heaven_do_combat_timer, erlang:send_after(1, self(), {apply_async, {?MODULE, do_combat2, []}})),
            ok;
        _ ->
            do_combat(Role, Type, Flag, UnitIds, Round, ARound, BRound,  AStatInfo, BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType)
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{ui_combat_type = UiCombatType}, #combat_result{end_type = EndType, result = Result, hurt_statistics = HurtStatistics, a_stat_info = AStatInfo, b_stat_info = BStatInfo},
    Combat = #combat{target_role_name = TargetName, round = CombatRound}, {?true, Flag, UnitIds, Round, ARound, BRound, ChapterId, OrderId, FormationType, PosInfo, StarInfo}) ->
    put(dungeon_heaven_hurt_statistics, [{Round, ARound, BRound, TargetName, HurtStatistics} | util:get(dungeon_heaven_hurt_statistics, [])]),
    {OldWinCount, OldLose} = util:get(dungeon_heaven_win_count, {0, 0}),

    %% 存储当前战斗结束回合数
    put(dungeon_heaven_combat_round, CombatRound),

    {WinCount, Lose} =
        case Result == ?COMBAT_RESULT_WIN of
            true ->
                put(dungeon_heaven_win_count, {OldWinCount + 1, OldLose}),
                {OldWinCount + 1, OldLose};
            _ ->
                put(dungeon_heaven_win_count, {OldWinCount, OldLose + 1}),
                {OldWinCount, OldLose + 1}
        end,
    %% 存储进攻方的部分数据 用于结算时计算星数
    AInfo = util:get(dungeon_heaven_a_info, []),
    case EndType == quit2 of
        true ->
            HpInfo = [{Pos, Hp, HpMax} || #{pos := Pos, hp := Hp, hp_max := HpMax} <- AStatInfo],
            put(dungeon_heaven_a_info, lists:keystore(ARound, 1, AInfo, {ARound, Combat#combat.round, FormationType, HpInfo})); %% 跳过1队策划要求不影响血量任务,要影响阵亡任务 设置为满血状态(待定)
        _ ->
            HpInfo = [{Pos, Hp, HpMax} || #{pos := Pos, hp := Hp, hp_max := HpMax} <- AStatInfo],
            put(dungeon_heaven_a_info, lists:keystore(ARound, 1, AInfo, {ARound, Combat#combat.round, FormationType, HpInfo}))
    end,
    if
        WinCount >= 2 orelse Lose >= 2 ->
            do_combat_over(Role, Flag, ChapterId, OrderId, PosInfo, EndType);
        EndType == quit -> %% 退出战斗
            do_combat_over(Role, Flag, ChapterId, OrderId, PosInfo, EndType);
        EndType == quit2 -> %% 退出1队战斗
            Arge = {?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType},
            do_next_combat(Role, Arge);
        Result == ?COMBAT_RESULT_WIN ->
            Arge = {?true, Flag, UnitIds, Round + 1, ARound, BRound + 1, AStatInfo, [], ChapterId, OrderId, PosInfo, StarInfo, EndType},
            do_next_combat(Role, Arge);
        true ->
            Arge = {?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType},
            do_next_combat(Role, Arge)
    end;
%%        Result == ?COMBAT_RESULT_WIN ->
%%            case UiCombatType == ?COMBAT_TYPE_DIAL_DUN_HEAVEN of
%%                true ->
%%                    put(dungeon_heaven_do_combat_arge, {?true, Flag, UnitIds, Round + 1, ARound, BRound + 1, AStatInfo, [], ChapterId, OrderId, PosInfo, StarInfo, EndType}),
%%                    put(dungeon_heaven_do_combat_timer, erlang:send_after(500, self(), {apply_async, {?MODULE, do_combat2, []}})),
%%                    ok;
%%                _ ->
%%                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound, BRound + 1, AStatInfo, [], ChapterId, OrderId, PosInfo, StarInfo, EndType)
%%            end;
%%        true ->
%%            case UiCombatType == ?COMBAT_TYPE_DIAL_DUN_HEAVEN of
%%                true ->
%%                    put(dungeon_heaven_do_combat_arge, {?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType}),
%%                    put(dungeon_heaven_do_combat_timer, erlang:send_after(5, self(), {apply_async, {?MODULE, do_combat2, []}})),
%%                    ok;
%%                _ ->
%%                    do_combat(Role, ?true, Flag, UnitIds, Round + 1, ARound + 1, BRound, [], BStatInfo, ChapterId, OrderId, PosInfo, StarInfo, EndType)
%%            end
%%    end;
combat_over(Role = #role{max_power = MaxPower, m_dun_heaven = #m_dungeon_heaven{buy_count = BuyCount, count = Count}}, #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = AStatInfo, hurt_statistics = HurtStatistics}, Combat = #combat{target_role_name = TargetName},
    {_, Flag, _UnitIds, _Round, _ARound, _BRound, ChapterId, OrderId, FormationType, PosInfo, _StarInfo}) ->
    HpInfo = [{Pos, Hp, HpMax} || #{pos := Pos, hp := Hp, hp_max := HpMax} <- AStatInfo],
    Cache = #{
        result => ?COMBAT_RESULT_WIN
        ,pos_info => PosInfo
        ,order => [Combat#combat.round]
        ,formation_type => [FormationType]
        ,a_hp_info => [HpInfo]
        ,a_round => 1
    },
    {NewRole0, PushDunList, PushChapterList, StarInfo} = dungeon_heaven:ref_dun_heaven(Role, Cache, ChapterId, OrderId),
    NewRole = holiday_holy_eqm:fire(NewRole0),
    holiday_fire_gift:fire(NewRole),
    {DropRole, AllAward} = combat_award(NewRole, Combat, ChapterId, OrderId, Flag),
    StarTemp = length([StateTemp || {_, StateTemp} <- StarInfo, StateTemp == ?true]),
    log:save(join, {NewRole, ?LS("天界副本"), util:fbin("~w-~w通关", [ChapterId, OrderId]), 1, MaxPower, util:fbin(?LS("~w星"), [StarTemp])}),
    sys_conn:pack_send(25206, {?COMBAT_RESULT_WIN, ChapterId, OrderId, StarInfo, AllAward, [{1,1,1,TargetName, HurtStatistics}]}),

    %% 推送章节变化数据
    {MaxDunId, PushChapterInfo} = chapter_push_info(PushChapterList),
    sys_conn:pack_send(25203, {Count, BuyCount, MaxDunId, PushChapterInfo}),
    sys_conn:pack_send(25204, {ChapterId, PushDunList}),

    erase(dungeon_heaven_hurt_statistics),
    erase(dungeon_heaven_win_count),
    erase(dungeon_heaven_a_info),
    erase(dungeon_heaven_combat_round),

    Star = calc_star(DropRole),
    rank_listener:handle(dungeon_heaven, DropRole, #{star => Star, time => date:unixtime()}),
    FireRole = role_trigger:fire([#evt_dun_heaven_perfectpass{chapter_id = ChapterId}, #evt_dun_heaven_win{}], DropRole),

    log:save(task, {Role, 1, ChapterId * 100 + OrderId, util:fbin(?T("天界副本-~w-~w"), [ChapterId, OrderId]), 90, ?LS("天界副本"), ?LS("战斗胜利")}),

    {ok, FireRole};
combat_over(Role = #role{m_dun_heaven = MDHeaven = #m_dungeon_heaven{count = Count, buy_count = BuyCount}}, #combat_result{end_type = EndType, hurt_statistics = HurtStatistics}, #combat{target_role_name = TargetName},
    {_, _Flag, _UnitIds, _Round, _ARound, _BRound, ChapterId, OrderId, _FormationType, _PosInfo, _StarInfo}) ->
    %% 战斗失败补偿1次次数 判断不会大于初始次数
    NewRole = Role#role{m_dun_heaven = MDHeaven#m_dungeon_heaven{count = min(dungeon_heaven_data:get_constant(refresh_number), Count + 1)}},
    case EndType == quit of
        true -> skip;
        _ -> sys_conn:pack_send(25206, {?COMBAT_RESULT_LOSE, ChapterId, OrderId, [], [], [{1,1,1,TargetName, HurtStatistics}]})
    end,
    log:save(task, {Role, 2, ChapterId * 100 + OrderId, util:fbin(?T("天界副本-~w-~w"), [ChapterId, OrderId]), 90, ?LS("天界副本"), ?LS("战斗失败")}),
    sys_conn:pack_send(25203, {Count + 1, BuyCount, 0, []}),
    erase(dungeon_heaven_hurt_statistics),
    erase(dungeon_heaven_win_count),
    erase(dungeon_heaven_a_info),
    erase(dungeon_heaven_combat_round),
    {ok, NewRole};
combat_over(Role, CombatResult, Combat, Arge) ->
    ?ERR("错误的参数~w", [{CombatResult, Combat, Arge}]),
    erase(dungeon_heaven_hurt_statistics),
    erase(dungeon_heaven_win_count),
    erase(dungeon_heaven_a_info),
    erase(dungeon_heaven_combat_round),
    {ok, Role}.
do_combat_over(Role = #role{max_power = MaxPower, m_dun_heaven = MDHeaven = #m_dungeon_heaven{count = Count, buy_count = BuyCount}}, Flag, ChapterId, OrderId, PosInfo, EndType) ->
    AllHurtStatistics = util:get(dungeon_heaven_hurt_statistics, []),
    erase(dungeon_heaven_hurt_statistics),
    erase(dungeon_heaven_combat_round),
    AInfo = erase(dungeon_heaven_a_info),
    sys_conn:pack_send(25216, {?COMBAT_TYPE_DIAL_DUN_HEAVEN, ?false}),
    erase('is_multiple_combat'),
    case erase(dungeon_heaven_win_count) of
        {WinCount, LoseCount} when WinCount > LoseCount ->
            Order = [Ord || {_ARound, Ord, _FormationType, _HpInfo} <- AInfo],
            Formations = [FormationType || {_ARound, _Ord, FormationType,  _HpInfo} <- AInfo],
            HpInfos = [HpInfo || {_ARound, _Ord, _FormationType, HpInfo} <- AInfo],
            Cache = #{
                result => ?COMBAT_RESULT_WIN
                ,pos_info => PosInfo
                ,order => Order
                ,formation_type => Formations
                ,a_hp_info => HpInfos
                ,a_round => 1
            },
            {NewRole0, PushDunList, PushChapterList, StarInfo} = dungeon_heaven:ref_dun_heaven(Role, Cache, ChapterId, OrderId),
            NewRole = holiday_holy_eqm:fire(NewRole0),
            holiday_fire_gift:fire(NewRole),
            {DropRole, AllAward} = combat_award(NewRole, #combat{}, ChapterId, OrderId, Flag),
            sys_conn:pack_send(25206, {?COMBAT_RESULT_WIN, ChapterId, OrderId, StarInfo, AllAward, AllHurtStatistics}),
            StarTemp = length([StateTemp || {_, StateTemp} <- StarInfo, StateTemp == ?true]),
            log:save(join, {NewRole, ?LS("天界副本"), util:fbin("~w-~w通关", [ChapterId, OrderId]), 1, MaxPower, util:fbin(?LS("~w星"), [StarTemp])}),

            %% 推送章节变化数据
            {MaxDunId, PushChapterInfo} = chapter_push_info(PushChapterList),
            sys_conn:pack_send(25203, {Count, BuyCount, MaxDunId, PushChapterInfo}),
            sys_conn:pack_send(25204, {ChapterId, PushDunList}),

            Star = calc_star(DropRole),
            rank_listener:handle(dungeon_heaven, DropRole, #{star => Star, time => date:unixtime()}),

            FireRole = role_trigger:fire([#evt_dun_heaven_perfectpass{chapter_id = ChapterId}, #evt_dun_heaven_win{}], DropRole),
            log:save(task, {Role, 1, ChapterId * 100 + OrderId, util:fbin(?T("天界副本-~w-~w"), [ChapterId, OrderId]), 90, ?LS("天界副本"), ?LS("战斗胜利")}),

            {ok, FireRole};
        _ ->
            NewRole = Role#role{m_dun_heaven = MDHeaven#m_dungeon_heaven{count = min(dungeon_heaven_data:get_constant(refresh_number), Count + 1)}},
            case EndType == quit of
                true -> skip;
                _ -> sys_conn:pack_send(25206, {?COMBAT_RESULT_LOSE, ChapterId, OrderId, [], [], AllHurtStatistics})
            end,
            log:save(task, {Role, 2, ChapterId * 100 + OrderId, util:fbin(?T("天界副本-~w-~w"), [ChapterId, OrderId]), 90, ?LS("天界副本"), ?LS("战斗失败")}),
            sys_conn:pack_send(25203, {Count + 1, BuyCount, 0, []}),
            {ok, NewRole}
    end.

%% 计算总星数
calc_star(#role{m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}) ->
    lists:sum([Star || #heaven_chapter{star = Star} <- L]).

%% 计算战斗奖励
combat_award(Role, Combat, ChapterId, OrderId, Flag) ->
    {Awards, Drops} = case Flag of
        ?true -> dungeon_heaven_data:get_f_award({ChapterId, OrderId});
        _ -> dungeon_heaven_data:get_award({ChapterId, OrderId})
    end,
    Items1 =
    case drop_lib:common_drop(Role, Drops) of
        [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
        _ -> []
    end,
    AllAward = item_lib:merge(Items1, Awards),
    {ok, DropRole, _} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_WIN, AllAward, ?LS("神装副本通关奖励"), util:fbin("章节:~w 关卡:~w 是否首通~w", [ ChapterId, OrderId, Flag])),
    {DropRole, AllAward}.

%% 判断关卡是否可以挑战
check_can_combat(Role = #role{m_dun_heaven = #m_dungeon_heaven{count = Count, chapter_list = L}}, ChapterId, OrderId) ->
    case check_open(Role) of
        {false, Msg} -> {false, Msg};
        _ when Count =< 0 ->
            {false, ?T("挑战次数不足")};
        _ ->
            case lists:keyfind(ChapterId, #heaven_chapter.id, L) of
                #heaven_chapter{dun_list = DunList} ->
                    case lists:keyfind(OrderId, #heaven_dun.id, DunList) of
                        #heaven_dun{state = ?dungeon_heaven_dun_state_none} ->
                            {false, ?T("该关卡未开启")};
                        #heaven_dun{state = State, star_info = StarInfo} ->
                            case dungeon_heaven_data:get_unit_id({ChapterId, OrderId}) of
                                UnitIds = [_|_] ->
                                    Flag = util:if_true(State == ?dungeon_heaven_dun_state_combat, ?true, ?false),
                                    {ok, UnitIds, Flag, StarInfo};
                                _ ->
                                    {false, ?T("参数错误")}
                            end;
                        _ ->
                            {false, ?T("没有该关卡信息")}
                    end;
                _ ->
                    {false, ?T("章节未开启")}
            end
    end.

%% @doc 判断是否开启神装副本
check_open(#role{lev = Lev}) ->
    LimitWorldLev = dungeon_heaven_data:get_constant(open_world_lev),
    WorldLev = world_lev:get_world_lev(),
    LimitLev = dungeon_heaven_data:get_constant(open_lev),
    LimitLev2 = dungeon_heaven_data:get_constant(open_lev_second),
    if
        Lev >= LimitLev2 -> ok;  %% 满足第2条件立刻开启
        LimitWorldLev > WorldLev -> {false, util:fbin(?T("世界等级~w级开启"), [LimitWorldLev])};
        LimitLev > Lev -> {false, util:fbin(?T("~w级开启"), [LimitLev])};
        true -> ok
    end.