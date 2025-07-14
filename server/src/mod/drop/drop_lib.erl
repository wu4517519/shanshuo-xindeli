%% ---------------------------------------
%% 掉落公告接口
%% @author whjing2012
%% @end
%% ---------------------------------------
-module(drop_lib).
-export([

     combat_drop/2              %% 战斗结束掉落，参数传入mon_bid
     ,gain_combat_drop/4        %% 战斗掉落发放
     ,gain_combat_drop/6        %% 战斗掉落发放
     ,do_gain_combat_drop/4

    , gm_drop_mon/3                 %% gm命令掉落，参数传入mon_bid
    , gm_drop/3                     %% gm命令掉落，参数传入drop_id

    , common_drop_items/2
    , common_drop/2
    , drop_notice/1
    , drop_notice/2
    , recalc_partner_exp/3
    , recalc_by_buff/2
    ,common_drop2/2
]).

-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("drop.hrl").
-include("unit.hrl").
-include("game_assets.hrl").
-include("gain.hrl").

%% @doc 战斗掉落
-spec combat_drop(#combat{}, a_win | b_win) -> [{role_id(), list()}].
combat_drop(#combat{ext_args = ExtArgs, combat_roles = Winner}, a_win) ->
    case lists:keyfind(unit, 1, ExtArgs) of
        {_, {_UnitId, _UnitPid, Bid}} ->
            fight_over_mon(Winner, 0, Bid, 0);
        _ ->
            []
    end;
combat_drop(_Combat, _Result) ->
    [].

%% @doc 战斗掉落发放
-spec gain_combat_drop(#role{}, #combat{}, 0|1|2, list()) -> {ok, #role{}, [{integer(), integer(), integer(), integer(), integer()}]}.
gain_combat_drop(Role, Combat, CombatResult, BaseRewards) ->
    gain_combat_drop(Role, Combat, CombatResult, BaseRewards, <<>>, <<>>).
gain_combat_drop(Role, Combat, CombatResult, BaseRewards, LogType, LogMsg) ->
    do_gain_combat_drop(Role, combat_unit_drop_assets(Role, Combat, CombatResult) ++ BaseRewards, LogType, LogMsg).

do_gain_combat_drop(Role, BaseRewards, LogType, LogMsg) ->
    BaseGL = format:val_to_gain(BaseRewards, drop),
    case role_gain:do(Role, BaseGL, #gain_loss_opts{is_continue = true}) of
        {ok, NRole, GainOpts} ->
            DropItems1 = format:gain_to_cli_drop(GainOpts),
            case LogType of
                <<>> -> skip;
                _ -> log:log_gain(GainOpts, Role, NRole, LogType, LogMsg)
            end,
            {ok, NRole, DropItems1};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
            {ok, Role, []}
    end.

%% @doc 这个地方根据自己战斗中伙伴的个数，来计算每个伙伴会获得的经验

recalc_partner_exp(Role, DropItems0, Num) ->
    DropItems = recalc_by_buff(Role, DropItems0),
    recalc_partner_exp_(DropItems, Num).

%% 判断有没有经验双倍和金币双倍
recalc_by_buff(Role, DropItem) ->
    ExpTimes = role_buff:exp_times(Role),
    CoinTimes = role_buff:coin_times(Role),
    recalc_by_buff_(ExpTimes, CoinTimes, DropItem, []).

recalc_by_buff_(_ExpTimes, _CoinTimes, [], Result) -> Result;
recalc_by_buff_(ExpTimes, CoinTimes, [{?assets_partner_exp, V} | T], Result) ->
    recalc_by_buff_(ExpTimes, CoinTimes,  T, [{?assets_partner_exp, trunc(V * ExpTimes)} |Result]);
recalc_by_buff_(ExpTimes, CoinTimes, [{?assets_coin, V} | T], Result) ->
    recalc_by_buff_(ExpTimes, CoinTimes,  T, [{?assets_coin, trunc(V * CoinTimes)} |Result]);
recalc_by_buff_(ExpTimes, CoinTimes, [G | T], Result) ->
    recalc_by_buff_(ExpTimes, CoinTimes,  T, [G |Result]).

recalc_partner_exp_(DropItems, 0) -> DropItems;
recalc_partner_exp_(DropItems, PartnerNum) ->
    {PartnerExp, Other} = split_partner_exp(DropItems),
    case PartnerExp of
        0 -> Other;
        _ -> [{?assets_partner_exp, trunc(PartnerExp / PartnerNum)} | Other]
    end.

split_partner_exp(DropItems) ->
    split_partner_exp(DropItems, {0, []}).

split_partner_exp([], Result) -> Result;
split_partner_exp([{?assets_partner_exp, Exp} | T], {PartnerExp, Other}) ->
    split_partner_exp(T, {PartnerExp + Exp, Other});
split_partner_exp([H | T], {PartnerExp, Other}) ->
    split_partner_exp(T, {PartnerExp, [H | Other]}).

%% 单位固定资产
combat_unit_drop_assets(_Role, #combat{ext_args = ExtArgs = [_ | _]}, ?COMBAT_RESULT_WIN) ->
    case lists:keyfind(unit, 1, ExtArgs) of
        {_, {_UnitId, _UnitPid, Bid}} ->
            case unit_data:get(Bid) of
                #unit_data{gain = Gain} -> Gain;
                _ -> []
            end;
        _ ->
            []
    end;
combat_unit_drop_assets(_Role, _Combat, _CombatResult) ->
    [].


%% @spec fight_over_mon(WinnerList, LeaderId, MonBid, DPid) -> [{RoleId, [{ItemBid, Bind, ItemNum}|..]}|..]
%% @doc 计算怪物掉落;战斗结束调用，传MonBid
fight_over_mon([], _LeaderId, _MonBid, _DPid) -> [];
fight_over_mon(Winner, LeaderId, MonBid, DPid) ->
    case unit_data:get(MonBid) of
        #unit_data{drop_id = DropId, act_drops = DropActivity} ->
            ADropList = get_activity_drop(DropActivity, []),
            fight_over_drop_list([DropId | ADropList], Winner, LeaderId, DPid, []);
        _ ->
            ?DEBUG("fight_over_mon::MonBid=~w", [MonBid]),
            []
    end.

%% 取活动掉落IDget_activity_drop
get_activity_drop([], Ret) -> Ret;
get_activity_drop([{AId, DropId} | T], Ret) ->
    case holiday_lib:is_open(AId) of
        true ->
            get_activity_drop(T, [DropId | Ret]);
        false ->
            get_activity_drop(T, Ret)
    end;
get_activity_drop([_H | T], Ret) ->
    get_activity_drop(T, Ret).

%% 执行多个id合并
fight_over_drop_list([], _DropRoleList, _LeaderId, _DPid, AllRoleItemList) -> AllRoleItemList;
fight_over_drop_list([DropId | T], DropRoleList, LeaderId, DPid, AllRoleItemList) ->
    RoleItemList = fight_over_drop(DropRoleList, LeaderId, DropId, DPid),
    ?DEBUG("RoleItemList ~w", [RoleItemList]),
    NAllRoleItemList = merge_drop_item(RoleItemList, AllRoleItemList, []),
    fight_over_drop_list(T, DropRoleList, LeaderId, DPid, NAllRoleItemList).

%%掉落叠加
merge_drop_item([], _ODropItem, Ret) -> Ret;
merge_drop_item([RDrop = {Rid, ItemList} | T], ODropItem, Ret) ->
    case lists:keyfind(Rid, 1, ODropItem) of
        false ->
            merge_drop_item(T, ODropItem, [RDrop | Ret]);
        {Rid, OItemList} ->
            ItemList1 = item_lib:merge(ItemList, []),
            NItemList = item_lib:merge(ItemList1, OItemList),
            merge_drop_item(T, ODropItem, [{Rid, NItemList} | Ret])
    end.

%% @spec fight_over_drop(WinnerList, LeaderId, MonBid, DPid) -> [{RoleId, [{ItemBid, Bind, ItemNum}|..]}|..]
%% @doc 计算掉落ID掉落；战斗结束调用，传DropId
fight_over_drop([], _LeaderId, _DropId, _DPid) -> [];
fight_over_drop(_DropRoleList, _LeaderId, 0, _DPid) -> [];%% 掉落ID是0的话,是正常的无掉落情况
fight_over_drop(DropRoleList, LeaderId, DropId, DPid) ->
    case drop_data:get(DropId) of
        DropTotal = #drop_total{notice_msg = NoticeMsg} ->
            %% 组装角色数据
            IsDungeon = is_pid(DPid),           %% 是否是副本;mon这边传过来的
            DropLimitFlag =
                case IsDungeon of
                    false -> ?drop_limit_flag_mon;
                    true -> ?drop_limit_flag_mon_cache
                end,
            DropRoleList2 = to_drop_role(DropRoleList),
            DropRoleList3 = to_drop_role_ext(DropRoleList2, DropTotal, DropLimitFlag),
            ?DEBUG("DropRoleList2 ~w", [DropRoleList2]),
            ?DEBUG("DropRoleList3 ~w", [DropRoleList3]),
            %% 进入掉落流程
%%             DropRoleLis4 = fight_over_drop_calc_num(DropRoleLis3, LeaderId, DropTotal),
            DropRoleList4 = drop_num(DropRoleList3, LeaderId, DropTotal),
            ?DEBUG("DropRoleList4 ~w", [DropRoleList4]),
            Result = drop_role2result(fight_over, DropRoleList4, NoticeMsg, DropId),
            ?DEBUG("DropId:~w Result ~w", [DropId, Result]),
            Result;
        _ ->
            ?ERR("掉落不存在::DropId=~w", [DropId]),
            []
    end.

%% @doc 计算掉落数量
drop_num(DropRoleList, LeaderId, DropTotal) ->
    case DropTotal#drop_total.allot of
        ?drop_allot_1_duzi ->   %% 如果是1:各人独自掉落，则每个人各自进入掉落物品个数计算，然后进入随机物品计算
            %% 计算每个人的掉落数量,存储起来，在下一层计算;
            F = fun(DropRole, Sum) ->
                {NumCommon, NumBest} = drop:calc_drop_num(DropTotal),
                [DropRole#drop_role{num_best = NumBest, num_common = NumCommon} | Sum]
            end,
            DropRoleList2 = lists:foldr(F, [], DropRoleList),
            drop_each(DropRoleList2, DropTotal, []);
        ?drop_allot_2_suiji ->  %% 如果是2:随机一队员，则先进入进入掉落物品个数计算，再进入物品分配流程：不放回抽取队员分配物品，所有成员都分配到后再放回（分配时随机分配极品/普通物品），最后进入随机物品计算
            {NumCommon, NumBest} = drop:calc_drop_num(DropTotal),
            %% 把掉落数量分配给每个玩家
            DropRoleList2 = allot_2_num(NumCommon, NumBest, DropRoleList),
            drop_each(DropRoleList2, DropTotal, []);
        ?drop_allot_3_duiyuan ->%% 如果是3:全队复制，则先进入掉落物品个数计算，再进入随机物品计算，最后进入分配流程：把掉落的物品复制多X-1份，分给每个队伍成员
            [DropRole | _] = DropRoleList,
            {NumCommon, NumBest} = drop:calc_drop_num(DropTotal),
            DropRoleList2 = [DropRole#drop_role{num_best = NumBest, num_common = NumCommon, is_person_limit = ?false}],
            Result = drop_each(DropRoleList2, DropTotal, []),
            case Result of
                [{_, GetItemList} | _] -> [{RoleId, GetItemList} || #drop_role{id = RoleId} <- DropRoleList];
                _ -> []
            end;
        ?drop_allot_4_duizhang ->%% 如果是4:只掉队长，则只有队长直接进入掉落物品个数计算，然后进入随机物品计算
            case lists:keyfind(LeaderId, #drop_role.id, DropRoleList) of
                false -> [];
                DropRole ->
                    {NumCommon, NumBest} = drop:calc_drop_num(DropTotal),
                    DropRole2 = DropRole#drop_role{num_best = NumBest, num_common = NumCommon},
                    drop_each([DropRole2], DropTotal, [])
            end;
        _ ->
            ?ERR("分配类型错误:~w", [DropTotal#drop_total.allot]),
            []
    end.

%% 掉落分配类型2，分配数量
allot_2_num(NumCommon, NumBest, DropRoleList) ->
    RoleNum = erlang:length(DropRoleList),
    NumList = lists:duplicate(RoleNum, {0, 0}),                  %% lists:duplicate(5, xx). [xx,xx,xx,xx,xx]
    NumList2 = allot_2_num_f1(NumCommon, NumBest, NumList),     %% 分堆
    NumList3 = list_util:rand_more(NumList2, RoleNum),
    DropRoleList2 = allot_2_num_f2(DropRoleList, NumList3, []),
    DropRoleList2.

%% 把珍品和普通数量分成数量堆;先处理珍品，然后处理普通
allot_2_num_f1(NumCommon, NumBest, R) when (NumBest =< 0) andalso (NumCommon =< 0) -> R;
allot_2_num_f1(NumCommon, NumBest, [{N1, N2} | R]) ->
    case NumCommon > 0 of
        true -> allot_2_num_f1(NumCommon - 1, NumBest, R ++ [{N1 + 1, N2}]);
        false ->
            case NumBest > 0 of
                true -> allot_2_num_f1(NumCommon, NumBest - 1, R ++ [{N1, N2 + 1}]);
                false -> [{N1, N2} | R]
            end
    end.

%% 把数量堆分给玩家
allot_2_num_f2(DropRoleList, NumList, R) when (DropRoleList == []) orelse (NumList == []) -> R;
allot_2_num_f2([DropRole | DropRoleList], [{NumCommon, NumBest} | NumList], R) ->
    DropRole2 = DropRole#drop_role{num_common = NumCommon, num_best = NumBest},
    allot_2_num_f2(DropRoleList, NumList, [DropRole2 | R]).

%% 循环执行每个人的掉落
drop_each([], _DropTotal, Result) -> Result;
drop_each(
    [DropRole = #drop_role{id = RoleId, career = Career, lev = Lev, num_best = NumBest, num_common = NumCommon
        , is_person_limit = IsPersonLimit} | DropRoleList],
    DropTotal, Result
) ->
    DropLimit = DropRole#drop_role.drop_limit,
    {GetCommonList, DropLimit2} = drop:drop_son(NumCommon, common, DropTotal, DropLimit, Career, Lev, IsPersonLimit),
    {GetBestList, DropLimit3} = drop:drop_son(NumBest, best, DropTotal, DropLimit2, Career, Lev, IsPersonLimit),
    drop_mgr:set_limit(RoleId, DropLimit3, DropRole#drop_role.limit_flag),
    {GetItemList, NoticeItems} = drop:drop_son2item(Career, Lev, GetCommonList, [], []),
    {GetItemList2, NoticeItems2} = drop:drop_son2item(Career, Lev, GetBestList, GetItemList, NoticeItems),
    DropRole2 = DropRole#drop_role{common_list = GetCommonList, best_list = GetBestList, item_list = GetItemList2, notice_list = NoticeItems2},
    Result2 = [DropRole2 | Result],
    drop_each(DropRoleList, DropTotal, Result2).

%% -------------------------------------- GM --------------------------------------

gm_drop_mon(Role, MonBid, Num) ->
    case unit_data:get(MonBid) of
        #unit_data{drop_id = DropId} ->
            gm_drop(Role, DropId, Num);
        _Other ->
            ?ERR("怪物掉落配置有问题!MonBid ~w, _Other ~w", [MonBid, _Other]),
            Role
    end.

gm_drop(Role, DropId, Num) ->
    #role{id = RoleId, lev = RoleLev, name = Name} = Role,
    WinnerList = [#combat_role{id = RoleId, name = Name, lev = RoleLev}],
    DPid = 0,
    ItemBidList = gm_drop_f1(Num, WinnerList, RoleId, DropId, DPid, []),
    ?INFO("~ts===dropid:~w num:~w items:~w", [Role#role.name, DropId, Num, ItemBidList]),
    GL = format:val_to_gain(ItemBidList, drop),
    case role_gain:do_notice(Role, GL) of
        {ok, TmpRole2} ->
            TmpRole2;
        _Other ->
            Role
    end.

gm_drop_f1(Num, _WinnerList, _Leader, _DropId, _DPid, ItemBidList) when Num =< 0 -> ItemBidList;
gm_drop_f1(Num, WinnerList, Leader, DropId, DPid, ItemBidList) ->
    ItemBidList2 =
        case fight_over_drop(WinnerList, Leader, DropId, DPid) of
            [{_, AddItemBidList} | _] ->
                item_lib:merge(ItemBidList, AddItemBidList);
            _ ->
                ItemBidList
        end,
    gm_drop_f1(Num - 1, WinnerList, Leader, DropId, DPid, ItemBidList2).

%% @doc 掉落道具信息
-spec common_drop_items(#role{}, pos_integer() | list()) -> {list(), list(), binary()}.
common_drop_items(Role, DropIds) ->
    case common_drop(Role, DropIds) of
        [{_, DropItems, NoticeItems, NoticeMsg}] -> {DropItems, NoticeItems, NoticeMsg};
        _ -> {[], [], <<>>}
    end.

%% @spec common_drop(RoleData, DropId) -> [{RoleId, [{ItemBid, Bind, ItemNum}|..], [], <<>>}|..]
%% RoleData = {RoleId, Career, Lev} | #role{} | #fight_object{}
%% @doc 普通常规掉落
common_drop(RoleData, DropIds) when is_list(DropIds) ->
    Fun = fun(DropId, L) ->
        case common_drop(RoleData, DropId) of
            L1 when L =:= [] ->
                L1;
            [{RoleId, AllList, NoticeList, NoticeMsg}] ->
                [{_, AllList1, NoticeList1, _}] = L,
                [{RoleId, item_lib:merge(AllList, AllList1), item_lib:merge(NoticeList, NoticeList1), NoticeMsg}];
            _ -> L
        end
    end,
    lists:foldl(Fun, [], DropIds);
common_drop(RoleData, DropId) when is_integer(DropId) ->
    try
        case drop_data:get(DropId) of
            DropTotal = #drop_total{notice_msg = NoticeMsg} ->
                DropRoleList = to_drop_role([RoleData]),
                DropTotal2 = DropTotal#drop_total{allot = ?drop_allot_1_duzi},
                DropRoleList2 = to_drop_role_ext(DropRoleList, DropTotal2, ?drop_limit_flag_common),
                LeaderId = 0,
                DropRoleList3 = drop_num(DropRoleList2, LeaderId, DropTotal),
                Result = drop_role2result(common, DropRoleList3, NoticeMsg),
                Result;
            _ ->
                ?ERR("common_drop::DropId=~w", [DropId]),
                []
        end 
    catch 
        X:Y -> 
            ?ERR("掉落处理出错:dropid:~w, ~w, ~w", [DropId, X, Y]),
            []
    end;
common_drop(_RoleData, _) ->
    [].

%% @doc 普通常规掉落 不合并物品
common_drop2(RoleData, DropIds) when is_list(DropIds) ->
    Fun = fun(DropId, L) ->
        case common_drop(RoleData, DropId) of
            L1 when L =:= [] ->
                L1;
            [{RoleId, AllList, NoticeList, NoticeMsg}] ->
                [{_, AllList1, NoticeList1, _}] = L,
                [{RoleId, AllList ++ AllList1, item_lib:merge(NoticeList, NoticeList1), NoticeMsg}];
            _ -> L
        end
          end,
    lists:foldl(Fun, [], DropIds);
common_drop2(_RoleData, _) ->
    [].
%% ========================== private ==========================

%% @doc 转#drop_role{}
%% #combat_role{},#role{},{RoleId, Career, Lev}
to_drop_role(WinnerList) ->
    to_drop_role_f1(WinnerList, []).

%% @doc 转掉落role
to_drop_role_f1([], R) -> R;
%% #combat_role{} 这里主要是战斗结束调过来用
to_drop_role_f1([#combat_role{id = Rid, name = Name, lev = Lev} | WinnerList], R) ->
    R2 = [#drop_role{id = Rid, name = Name, lev = Lev} | R],
    to_drop_role_f1(WinnerList, R2);
%% #role{} 翻牌传过来的
to_drop_role_f1([#role{id = Id, name = Name, career = Career, lev = Lev} | RoleList], R) ->
    R2 = [#drop_role{id = Id, name = Name, career = Career, lev = Lev} | R],
    to_drop_role_f1(RoleList, R2);
%% {RoleId, Career, Lev}
to_drop_role_f1([{RoleId, Career, Lev} | WinnerList], R) ->
    R2 = [#drop_role{id = RoleId, career = Career, lev = Lev} | R],
    to_drop_role_f1(WinnerList, R2);
%% {RoleId, Name, Career, Lev}
to_drop_role_f1([{RoleId, Name, Career, Lev} | WinnerList], R) ->
    R2 = [#drop_role{id = RoleId, name = Name, career = Career, lev = Lev} | R],
    to_drop_role_f1(WinnerList, R2).

%% 增加扩展参数；
to_drop_role_ext(DropRoleList, DropTotal, LimitFlag) ->
    F = fun(XDropRole = #drop_role{id = Id}, Sum) ->
        DropLimt = drop_mgr:get_limit(Id, LimitFlag),
        [XDropRole#drop_role{drop_total = DropTotal, drop_limit = DropLimt, limit_flag = LimitFlag} | Sum]
    end,
    lists:foldl(F, [], DropRoleList).

%% 把drop_role转换成物品列表和资产列表
drop_role2result(common, DropSonList, NoticeMsg) ->
    F = fun(#drop_role{id = Id, item_list = ItemList, notice_list = NoticeList, name = Name}, Sum) ->
        NewNotice =
        if NoticeMsg =:= <<>> -> <<>>;
            NoticeList =:= [] -> <<>>;
            true ->
                ItemStr = item_to_binary(NoticeList, <<>>),
                replace_str(NoticeMsg, color:format({name, Id, Name}), ItemStr)
        end,
        [{Id, ItemList, NoticeList, NewNotice} | Sum]
    end,
     lists:foldl(F, [], DropSonList).

drop_role2result(fight_over, DropSonList, NoticeMsg, DropId) ->
    ?DEBUG("NoticeMsg ~s", [NoticeMsg]),
    F = fun(#drop_role{id = Id, item_list = ItemList, notice_list = NoticeList, name = Name}, Sum) ->
        ?DEBUG("NoticeList ~w", [NoticeList]),
        if NoticeMsg =:= <<>> -> ignore;
            NoticeList =:= [] -> ignore;
            true ->
                ItemStr = item_to_binary(NoticeList, <<>>),
                NoticeStr = replace_str(NoticeMsg, color:format({name, Id, Name}), ItemStr),
                drop_notice(DropId, NoticeStr)
        end,
        [{Id, ItemList} | Sum]
    end,
    lists:foldl(F, [], DropSonList).

item_to_binary([], Result) -> Result;
item_to_binary([{Id, Num}|T], Result) when Id < 10000->%% 处理资产
    Name =  color:format({assets, Id}),
    NResult = util:format("~ts, ~w ~ts", [Result, Num, Name]),
    item_to_binary(T, NResult);
item_to_binary([{Id, Num}|T], Result) ->
    ?DEBUG("{Id, Num} ~w", [{Id, Num}]),
    Name = color:format({item, {Id, Num}}),
    NResult =
    case Result of
        <<>> -> Name;
        _ -> util:format("~ts 、~ts", [Result, Name])
    end,
    item_to_binary(T, NResult).

%% 替换名字和物品描述
replace_str(Str, Name, ItemStr) ->
    Str1 = re:replace(Str, "#name#", Name, [{return, binary}]),
    re:replace(Str1, "#item#", ItemStr, [{return, binary}]).

drop_notice(undefined) -> ok;
drop_notice(<<>>) -> ok;
drop_notice("") -> ok;
drop_notice([I | T]) when is_binary(I) ->
    drop_notice(I),
    drop_notice(T);
drop_notice(Notice) -> notice:broadcast(rumor_left_top, Notice).

drop_notice(_DropId, <<>>) -> ok;
drop_notice(DropId, Notice) ->
    case catch ?gs_call(drop_mgr, {notice_interval, DropId}) of
        {ok, true} ->
            notice:broadcast(rumor_left_top, Notice);
        _Other ->
            ignore
    end.
