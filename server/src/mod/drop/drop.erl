%% ---------------------------------------
%% 掉落
%% @author whjing2012
%% @end
%% ---------------------------------------
-module(drop).

-export([
     get_key/1                 %% 存储的key

    , calc_drop_num/1
%%     , calc_drop_1type/7         %% 1类型的掉落
    , drop_son/7

    , get_time_val/2
    , set_time_val/4
    , unset_time_val/2

    , get_count_val/2
    , set_count_val/4
    , unset_count_val/2

    , init_down_val/1
    , get_down_val/2
    , set_down_val/4
    , unset_down_val/2

    , init_up_val/1
    , get_up_val/2
    , set_up_val/4
    , unset_up_val/2

    , up_limit/4
    , drop_son2item/5           %% 掉落子类型，转物品
    , is_group_item/1
]).

-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("drop.hrl").

get_key(#drop_son{drop_id = DropId, item_bid = ItemBid}) ->
    {DropId, ItemBid}.

%% @doc 第一步，计算掉落数量
calc_drop_num(#drop_total{super_r = PBest, first_r = Pa, second_r = Pb, third_r = Pc}) ->
    RandBest = util:rand(1, 10000),
    case RandBest =< PBest of
        true -> {calc_drop_num_common([Pb, Pc], 0), 1};
        false -> {calc_drop_num_common([Pa, Pb, Pc], 0), 0}
    end.

%% @doc pb,pc,pd,pe的掉落数量
calc_drop_num_common([], R) -> R;
calc_drop_num_common([PP|L], R) ->
    Rand = util:rand(1, 10000),
    case Rand =< PP of
        true -> calc_drop_num_common(L, R+1);
        false -> calc_drop_num_common(L, R)
    end.

%% ---------- 计算掉落 ----------

%% @doc 计算掉落物品;
drop_son(DropNum, Label, DropTotal, DropBag, Career, Lev, IsPersonLimit) ->
    drop_more(DropNum, Label, DropTotal, DropBag, Career, Lev, IsPersonLimit, []).

%% @doc {结果,掉落背包}  循环掉落多个
%%           掉落数量  珍品标签  配置数据     掉落背包  职业      等级
drop_more(DropNum, _Label, _DropTotal, DropBag, _Career, _Lev, _IsPersonLimit, R) when DropNum =< 0 ->
    {R, DropBag};
drop_more(DropNum, Label, DropTotal, DropBag, Career, Lev, IsPersonLimit, R) ->
    {TmpDropSon, DropBag2} = drop_one(Label, DropTotal, DropBag, Career, Lev, IsPersonLimit),
    R2 =
        case TmpDropSon of
            #drop_son{} -> [TmpDropSon|R];
            _ -> R
        end,
    drop_more(DropNum-1, Label, DropTotal, DropBag2, Career, Lev, IsPersonLimit, R2).

%% @doc {}  掉落单个
drop_one(Label, DropTotal=#drop_total{drop_id = DropId}, DropBag, Career, Lev, IsPersonLimit) ->
    %% 根据标签确定珍品和普通
    DropSonList0 =
        case Label of
            best -> drop_data:best_list(DropId);
            common -> drop_data:common_list(DropId)
        end,
    %% 过滤概率为0的，怕策划填错数据
    DropSonList = [XDropSon||XDropSon<-DropSonList0, XDropSon#drop_son.rand>0],
    WorldLev = 0, %% world_lev:get_world_lev(),
    DropSonList2 =
        if
            IsPersonLimit == ?false -> DropSonList;
            true -> filter_condtion(Career, Lev, WorldLev, DropSonList)
        end,
    %% 过滤限制条件的#drop_son{}
    DropSonList3 = filter_limit(DropTotal, DropBag, DropSonList2),
    %% 随机
    DropSon =
        case DropSonList3 == [] of
            true -> undefined;
            false ->
                case find_up_val(DropSonList3, DropBag) of      %% 先找保底的
                    {ok, TmpDropSon} -> TmpDropSon;
                    _ ->
                        case list_util:keyrand(DropSonList3, #drop_son.rand) of
                            TmpDropSon2 = #drop_son{} -> TmpDropSon2;
                            _ -> undefined
                        end
                end
        end,
    %% 更新限制
    DropBag2 = up_limit(DropSonList, DropSon, DropBag, IsPersonLimit),
    {DropSon, DropBag2}.

%% 更新限制条件
up_limit([], _GetDropSon, DropBag, _IsPersonLimit) -> DropBag;
up_limit([DropSon|DropSonList], GetDropSon, DropBag, IsPersonLimit) ->
    DropBag2 =
    case IsPersonLimit == ?true of
        false -> DropBag;
        true -> up_limit_personal(DropSon, GetDropSon, DropBag)
    end,
    up_limit_global(DropSon, GetDropSon),
    up_limit(DropSonList, GetDropSon, DropBag2, IsPersonLimit).

drop_son2item(_Career, _Lev, [], R, N) -> {R, N};
drop_son2item(Career, Lev, [#drop_son{drop_id = DropId, item_bid = ItemBid, item_num = ItemNum, bind = Bind, is_notice = IsNotice}|DropSonList], R, N) ->
    {R2, NewItemBid}=
    case is_group_item(ItemBid) of%% 处理掉落组,
    % case ItemBid<10000 of
        true ->
            case group2item(Career, Lev, ItemBid) of%% 从掉落组里面取一个物品出来
                #drop_group{item_bid = ItemBid2, item_num = ItemNum2, bind = Bind2} ->
                    {item_lib:merge([{ItemBid2, Bind2, ItemNum2}], R), ItemBid2}; 
                _ ->
                    ?ERR("[~w]掉落组配置数据异常:Career:~w Lev:~w ItemBid:~w", [DropId, Career, Lev, ItemBid]),
                    R
            end;
        false ->
            {item_lib:merge([{ItemBid, Bind, ItemNum}], R), ItemBid} 
    end,
    N2 =
    case IsNotice of
        ?true -> [{NewItemBid, ItemNum}|N];
        _ -> N
    end,
    drop_son2item(Career, Lev, DropSonList, R2, N2).

group2item(Career, Lev, GroupId) ->
    DropGroupList = drop_data:drop_group(GroupId),
    DropGroupList2 = group2item_f1(Career, Lev, DropGroupList, []),
    list_util:keyrand(DropGroupList2, #drop_group.rand).

group2item_f1(_Career, _Lev, [], R) -> R;
group2item_f1(Career, Lev, [DropGroup|DropGroupList], R) ->
    R2 =
    case filter_condtion_career(Career, DropGroup) of
        false -> R;
        true ->
            case filter_condtion_lev(Lev, DropGroup) of
                false -> R;
                true -> [DropGroup|R]
            end
    end,
    group2item_f1(Career, Lev, DropGroupList, R2).

%% 过滤过期的值；注意，0不清的;存的时候注意不要存0，0是特殊的
filter_timeout_val([], R, _Now) -> R;
filter_timeout_val([{K, Val, Timeout}|L], R, Now) ->
    R2 =
    case Timeout == 0 of
        true -> [{K, Val, Timeout}|R];
        false ->
            case (Timeout > Now) of
                true -> [{K, Val, Timeout}|R];
                false -> R
            end
    end,
    filter_timeout_val(L, R2, Now).

%% ---------- 每隔X时间最多出现Y次 ----------


%% get_time_val(Mix, Key) -> {Val, TimeOut}
%% @doc 获取临时变量;
get_time_val(#drop_limit{time_val = TimeVal}, Key) when is_list(TimeVal) ->
    case lists:keyfind(Key, 1, TimeVal) of
        false -> {0, 0};
        {_, Val, TimeOut} ->
            Now = date:unixtime(),
            case Now>= TimeOut of
                true -> {0, 0};
                false -> {Val, TimeOut}
            end
    end.

%% set_time_val(DropBag) -> DropBag
%% @doc 设置临时变量
set_time_val(DropLimit = #drop_limit{time_val = TimeVal}, Key, Val, TimeOut) ->
    TimeVal2 = lists:keystore(Key, 1, TimeVal, {Key, Val, TimeOut}),
    DropLimit#drop_limit{time_val = TimeVal2}.

%% unset_time_val(DropBag) -> DropBag
%% @doc 删除临时变量
unset_time_val(DropLimit = #drop_limit{time_val = TimeVal}, Key) ->
    TimeVal2 = lists:keydelete(Key, 1, TimeVal),
    DropLimit#drop_limit{time_val = TimeVal2}.

%% ---------- 每隔X次最多出现Y次 ----------

get_count_val(#drop_limit{count_val = CountVal}, Key) ->
    case lists:keyfind(Key, 1, CountVal) of
        false -> {0, 0};
        {_, Num, MaxNum} -> {Num, MaxNum}
    end.

set_count_val(DropLimit = #drop_limit{count_val = CountVal}, Key, Val, MaxVal) ->
    CountVal2 = lists:keystore(Key, 1, CountVal, {Key, Val, MaxVal}),
    DropLimit#drop_limit{count_val = CountVal2}.

unset_count_val(DropLimit = #drop_limit{count_val = CountVal}, Key) ->
    CountVal2 = lists:keydelete(Key, 1, CountVal),
    DropLimit#drop_limit{count_val = CountVal2}.

%% ---------- 下限;多少次不出 ----------

init_down_val(DropLimit = #drop_limit{down_val = DownVal}) ->
    Now = date:unixtime(ms),
    DownVal2 = filter_timeout_val(DownVal, [], Now),
    DropLimit#drop_limit{down_val = DownVal2}.

get_down_val(#drop_limit{down_val = DownVal}, Key) ->
    case lists:keyfind(Key, 1, DownVal) of
        false -> {0, 0};
        {_, Val, TimeOut} ->
            case TimeOut == 0 of
                true -> {Val, TimeOut};
                false ->
                    Now = date:unixtime(),
                    case Now>= TimeOut of
                        true -> {0, 0};
                        false -> {Val, TimeOut}
                    end
            end
    end.

set_down_val(DropLimit = #drop_limit{down_val = DownVal}, Key, Val, TimeOut) ->
    DownVal2 = lists:keystore(Key, 1, DownVal, {Key, Val, TimeOut}),
    DropLimit#drop_limit{down_val = DownVal2}.

unset_down_val(DropLimit = #drop_limit{down_val = DownVal}, Key) ->
    DownVal2 = lists:keydelete(Key, 1, DownVal),
    DropLimit#drop_limit{down_val = DownVal2}.

%% ---------- 上限;多少次必出 ----------

init_up_val(DropLimit = #drop_limit{up_val = UpVal}) ->
    Now = date:unixtime(ms),
    UpVal2 = filter_timeout_val(UpVal, [], Now),
    DropLimit#drop_limit{up_val = UpVal2}.

get_up_val(#drop_limit{up_val = UpVal}, Key) ->
    case lists:keyfind(Key, 1, UpVal) of
        false -> {0, 0};
        {_, Val, TimeOut} ->
            case TimeOut==0 of
                true -> {Val, TimeOut};
                false ->
                    Now = date:unixtime(),
                    case Now>= TimeOut of
                        true -> {0, 0};
                        false -> {Val, TimeOut}
                    end
            end
    end.

set_up_val(DropLimit = #drop_limit{up_val = UpVal}, Key, Val, TimeOut) ->
    NumVal2 = lists:keystore(Key, 1, UpVal, {Key, Val, TimeOut}),
    DropLimit#drop_limit{up_val = NumVal2}.

unset_up_val(DropLimit = #drop_limit{up_val = UpVal}, Key) ->
    UpVal2 = lists:keydelete(Key, 1, UpVal),
    DropLimit#drop_limit{up_val = UpVal2}.

%% ====================== private ======================

%% 过滤 职业、等级
filter_condtion(Career, Lev, WorldLev, DropSonList) ->
    filter_condtion_f1(Career, Lev, WorldLev, DropSonList, []).

filter_condtion_f1(_Career, _Lev, _WorldLev, [], R) -> R;
filter_condtion_f1(Career, Lev, WorldLev, [DropSon|DropSonList], R) ->
    IsOk = filter_condtion_career(Career, DropSon),
    IsOk2 =
    case IsOk of
        false -> false;
        true -> filter_condtion_lev(Lev, DropSon)
    end,
    IsOk3 =
        case IsOk2 of
            false -> false;
            true -> filter_condtion_world_lev(WorldLev, DropSon)
        end,
    R2 =
    case IsOk3 of
        true -> [DropSon|R];
        false -> R
    end,
    filter_condtion_f1(Career, Lev, WorldLev, DropSonList, R2).

filter_condtion_career(Career, #drop_son{career = NeedCareer}) ->
    filter_condtion_career(Career, NeedCareer);
filter_condtion_career(Career, #drop_group{career = NeedCareer}) ->
    filter_condtion_career(Career, NeedCareer);
filter_condtion_career(_Career, 0) ->
    true;
filter_condtion_career(Career, NeedCareer) ->
    Career =:= NeedCareer.

filter_condtion_lev(Lev, #drop_son{lev = NeedLev}) ->
    filter_condtion_lev(Lev, NeedLev);
filter_condtion_lev(Lev, #drop_group{lev = NeedLev}) ->
    filter_condtion_lev(Lev, NeedLev);
filter_condtion_lev(Lev, {Min, Max}) ->
    (Lev>=Min) andalso (Lev=<Max);
filter_condtion_lev(_Lev, _NeedLev) ->
    true.

filter_condtion_world_lev(WorldLev, #drop_son{world_lev = NeedLev}) ->
    filter_condtion_world_lev(WorldLev, NeedLev);
filter_condtion_world_lev(WorldLev, {Min, Max}) ->
    (WorldLev>=Min) andalso (WorldLev=<Max);
filter_condtion_world_lev(_WorldLev, _NeedLev) ->
    true.

%% 过滤限制掉落
filter_limit(DropTotal, DropBag, DropSonList) ->
    filter_limit_f1(DropTotal, DropBag, DropSonList, []).

filter_limit_f1(_DropTotal, _DropBag, [], R) -> R;
filter_limit_f1(DropTotal, DropBag, [DropSon|DropSonList], R) ->
    IsOk =
    case filter_limit_personal(DropTotal, DropBag, DropSon) of
        false -> false;
        true -> filter_limit_global(DropSon)
    end,
    R2 =
    case IsOk of
        true -> [DropSon|R];
        false -> R
    end,
    filter_limit_f1(DropTotal, DropBag, DropSonList, R2).

%% --------- 检测个人的 ----------
filter_limit_personal(#drop_total{allot = Allot}, DropBag, DropSon) ->
    if
        Allot == 3 -> true;
        true ->
            case filter_limit_personal_self_time(DropBag, DropSon) of
                false -> false;
                true ->
                    case filter_limit_personal_self_count(DropBag, DropSon) of
                        false -> false;
                        true ->
                            filter_limit_personal_down(DropBag, DropSon)
                    end
            end
    end.


%% 100秒内最多出现20次
filter_limit_personal_self_time(DropBag, DropSon = #drop_son{self_time = SelfTime}) ->
    case SelfTime of
        {_Time, Count} ->
            {Val, _TimeOut} = get_time_val(DropBag, get_key(DropSon)),
            Val < Count;
        _ -> true
    end.

%% 200次内最多出现10次
filter_limit_personal_self_count(DropBag, DropSon = #drop_son{self_count = SelfCount}) ->
    case SelfCount of
        {_MaxCount, Count} ->
            {Val, _MaxVal} = get_count_val(DropBag, get_key(DropSon)),
            Val < Count;
        _ -> true
    end.

%% 20次内必不出
filter_limit_personal_down(DropBag, DropSon = #drop_son{self_down = Down}) ->
    case Down of
        {_Type, Count} ->
            {Val, _MaxVal} = get_down_val(DropBag, get_key(DropSon)),
            Val >= Count;
        _ -> true
    end.

%% ---------- 全服检测 -----------

filter_limit_global(DropSon) ->
    case filter_limit_global_src_time(DropSon) of
        false -> false;
        true -> filter_limit_global_count_time(DropSon)
    end.

filter_limit_global_src_time(DropSon = #drop_son{srv_time = SrcTime}) ->
    case SrcTime of
        {_Time, Count} ->
            {Val, _} = drop_mgr:get_time_val(get_key(DropSon)),
            Val < Count;
        _ -> true
    end.

filter_limit_global_count_time(DropSon = #drop_son{srv_count = SrcCount}) ->
    case SrcCount of
        {_, Count} ->
            {Val, _} = drop_mgr:get_count_val(get_key(DropSon)),
            Val < Count;
        _ -> true
    end.

%% ---------- 保底 X次必出物品 -----------

%% 查找X次必出物品
find_up_val([], _DropBag) -> {error, not_found};
find_up_val([DropSon = #drop_son{self_up = Up}|DropSonList], DropBag) ->
    case Up of
        {_, Count} ->
            {Val, _TimeOut} = get_up_val(DropBag, get_key(DropSon)),
            % ?INFO("Val=~w", [Val]),
            case Val>=Count of
                true -> {ok, DropSon};
                false -> find_up_val(DropSonList, DropBag)
            end;
        _ -> find_up_val(DropSonList, DropBag)
    end.

%% ---------- 全服检测 -----------

up_limit_personal(DropSon, GetDropSon, DropBag) ->
    DropBag2 = up_limit_personal_time_val(DropSon, GetDropSon, DropBag),
    DropBag3 = up_limit_personal_count_val(DropSon, GetDropSon, DropBag2),
    DropBag4 = up_limit_personal_down_val(DropSon, GetDropSon, DropBag3),
    DropBag5 = up_limit_personal_up_val(DropSon, GetDropSon, DropBag4),
    DropBag5.

up_limit_personal_time_val(DropSon = #drop_son{self_time = SelfTime}, GetDropSon, DropBag) ->
    case SelfTime of
        {Time, _Count} ->
            case is_equal(DropSon, GetDropSon) of
                true ->
                    Key = get_key(DropSon),
                    {Val, TimeOut} = get_time_val(DropBag, Key),
                    TimeOut2 =
                    case TimeOut==0 of
                        true ->
                            case Time of
                                day_count ->    %% 时间到晚上0点截止
                                    date:unixtime(zero) + 86400;
                                _ ->
                                    date:unixtime() + Time
                            end;
                        false -> TimeOut
                    end,
                    TmpDropBag = set_time_val(DropBag, Key, Val + 1, TimeOut2),
                    TmpDropBag;
                false -> DropBag
            end;
        _ -> DropBag
    end.

up_limit_personal_count_val(DropSon = #drop_son{self_count = SelfCount}, GetDropSon, DropBag) ->
    case SelfCount of
        {MaxCount, _Count} ->
            AddCount =
            case is_equal(DropSon, GetDropSon) of
                true -> 1;
                false -> 0
            end,
            Key = get_key(DropSon),
            {Val, MaxVal} = get_count_val(DropBag, Key),
            case MaxVal+1 >= MaxCount of
                true -> unset_count_val(DropBag, Key);      %% 清掉
                false -> set_count_val(DropBag, Key, Val+AddCount, MaxVal+1)
            end;
        _ -> DropBag
    end.

up_limit_personal_down_val(DropSon = #drop_son{self_down = DownVal}, GetDropSon, DropBag) ->
    % ?INFO("----- up_limit_personal_down_val::~w", [DropSon#drop_son.item_bid]),
    case DownVal of
        {Type, _Count} ->
            Key = get_key(DropSon),
            Now = date:unixtime(),
            {Val, TimeOut} = get_down_val(DropBag, Key),
            case is_equal(DropSon, GetDropSon) andalso Now >= TimeOut of
                false ->
                    TimeOut2 =
                    case Type == 0 of
                        true -> 0;
                        false ->
                            case TimeOut == 0 of
                                true -> date:unixtime() + get_down_up_time(Type);
                                false -> TimeOut
                            end
                    end,
                    set_down_val(DropBag, Key, Val + 1, TimeOut2);
                true -> unset_down_val(DropBag, Key)
            end;
        _ -> DropBag
    end.

up_limit_personal_up_val(DropSon = #drop_son{self_up = UpVal}, GetDropSon, DropBag) ->
    case UpVal of
        {Type, _Count} ->
            Key = get_key(DropSon),
            case is_equal(DropSon, GetDropSon) of
                false ->
                    {Val, TimeOut} = get_up_val(DropBag, Key),
                    TimeOut2 =
                    case Type == 0 of
                        true -> 0;
                        false ->
                            case TimeOut == 0 of
                                true -> date:unixtime() + get_down_up_time(Type);
                                false -> TimeOut
                            end
                    end,
                    set_up_val(DropBag, Key, Val + 1, TimeOut2);
                true -> unset_up_val(DropBag, Key)
            end;
        _ -> DropBag
    end.

%% 更新全服限制
up_limit_global(DropSon, GetDropSon) ->
    up_limit_global_time_val(DropSon, GetDropSon),
    up_limit_global_count_val(DropSon, GetDropSon).

up_limit_global_time_val(DropSon = #drop_son{srv_time = SrcTime}, GetDropSon) ->
    case SrcTime of
        {Time, _Count} ->
            case is_equal(DropSon, GetDropSon) of
                true ->
                    Key = get_key(DropSon),
                    {Val, TimeOut} = drop_mgr:get_time_val(Key),
                    TimeOut2 =
                    case TimeOut==0 of
                        true -> date:unixtime() + Time;
                        false -> TimeOut
                    end,
                    drop_mgr:set_time_val(Key, Val + 1, TimeOut2);
                false -> ok
            end;
        _ -> ok
    end.

up_limit_global_count_val(DropSon = #drop_son{srv_count = SrcCount}, GetDropSon) ->
    case SrcCount of
        {MaxCount, _Count} ->
            AddCount =
            case is_equal(DropSon, GetDropSon) of
                true -> 1;
                false -> 0
            end,
            Key = get_key(DropSon),
            % ?INFO("Key=~w", [Key]),
            {Val, MaxVal} = drop_mgr:get_count_val(Key),
            % ?INFO("{Val, MaxVal}=~w, MaxCount=~w", [{Val, MaxVal}, MaxCount]),
            case MaxVal+1 >= MaxCount of
                true -> drop_mgr:unset_count_val(Key);
                false -> drop_mgr:set_count_val(Key, Val+AddCount, MaxVal+1)
            end;
        _ -> ok
    end.

is_equal(#drop_son{drop_id = DropId, item_bid = ItemBid, item_num = ItemNum},
         #drop_son{drop_id = DropId2, item_bid = ItemBid2, item_num = ItemNum2}) ->
    (DropId==DropId2) andalso (ItemBid==ItemBid2) andalso (ItemNum==ItemNum2);
is_equal(_, _) -> false.

get_down_up_time(0) -> 0;
get_down_up_time(1) -> ?hour_s(24);
get_down_up_time(2) -> ?hour_s(48);
get_down_up_time(3) -> ?hour_s(72);
get_down_up_time(_) -> ?hour_s(168).

%% @doc 是否是掉落组物品
is_group_item(?partner_gain_id) -> false;
is_group_item(ItemBid) -> (ItemBid>=1000) andalso (ItemBid < 10000).
