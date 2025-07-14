%%%-------------------------------------------------------------------
%%% @author yzq <741287960@qq.com>
%%% @copyright (C) 2018, yzq
%%% @doc
%%% 资产兑换
%%% @end
%%% Created : 5 June 2018 by yzq
%%%-------------------------------------------------------------------
-module(convert).

%% API
-export([
    init_wish/0
    ,init/0
    ,gm/2
    ,login/1
    ,convert_assets/3
    ,wish/1
    ,reward/1
    ,push_info/1
    ,push_ext_rate/1
    ,push_coin/1
    ,buy_coin/2
    ,apply_coin_timer/1
    ,gm_ref/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("wish.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("dungeon.hrl").
-include("log.hrl").
-include("convert.hrl").
-include("timer.hrl").
-include("assets.hrl").
-include("holiday.hrl").
-include("trigger.hrl").

-define(convert_coin, 1).     %% 兑换金币
-define(convert_silver, 2).   %% 兑换银币

-define(boom_rate, 2).        %% 暴击倍数

%% gm 重置一轮点击次数
gm_ref(Role = #role{m_convert = MConvert}) ->
    {ok, Role#role{m_convert = MConvert#m_convert{coin_list = []}}}.

%% @doc 许愿数据初始化
-spec init_wish() -> #m_wish{}.
init_wish() -> #m_wish{}.

%% @doc 数据初始化
-spec init() -> #m_convert{}.
init() -> #m_convert{}.

%% @doc 角色登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    {ok, add_coin_timer(Role)}.

%% @doc gm处理
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role, {clear_coin_timer}) ->
    role:apply(async, self(), {?MODULE, apply_coin_timer, []}),
    {ok, Role}.

%% @doc 兑换资产
-spec convert_assets(pos_integer(), pos_integer(), #role{}) -> {false, bitstring()} | {ok, #role{}}.
convert_assets(Type = ?convert_coin, Id, Role) ->
    case convert_data:convert_coin(Id) of
        {Price, Coin} ->
            Loss = #loss{label = gold, val = Price, msg = ?T("钻石不足")},
            NewCoin = calc_ext_gain(Type, Coin, Role),
            Gain = #gain{label = coin, val = NewCoin, flag = convert},
            GL = [Loss, Gain],
            case role_gain:do_notice(Role, GL) of
                {ok, NewRole} ->
                    log:log_gain(GL, Role, NewRole, ?log_convert, util:fbin("金币兑换:~w", [Id])),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} -> {false, Msg};
                _ -> {false, ?T("当前无法进行兑换")}
            end;
        _ ->
            ?ERR("错误的金币兑换编号: ~w", [Id]),
            {false, ?T("当前无法进行兑换")}
    end;
convert_assets(Type = ?convert_silver, Id, Role) ->
    case convert_data:convert_silver_coin(Id) of
        {Price, Coin} ->
            Loss = #loss{label = gold, val = Price, msg = ?T("钻石不足")},
            NewCoin = calc_ext_gain(Type, Coin, Role),
            Gain = #gain{label = silver_coin, val = NewCoin, flag = convert},
            GL = [Loss, Gain],
            case role_gain:do_notice(Role, GL) of
                {ok, NewRole} ->
                    log:log_gain(GL, Role, NewRole, ?log_convert, util:fbin("银币兑换:~w", [Id])),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} -> {false, Msg};
                _ -> {false, ?T("当前无法进行兑换")}
          end;
        _ ->
            ?ERR("错误的银币兑换编号: ~w", [Id]),
            {false, ?T("当前无法进行兑换")}
    end;
convert_assets(_Type, _Id, _Role) ->
    ?ERR("错误的兑换类型: ~w", [_Type]),
    {false, ?T("当前无法进行兑换")}.

%% @doc 许愿
-spec wish(#role{}) -> {false, bitstring()} | {ok, #role{}}.
wish(Role = #role{m_vip = #m_vip{lev = VipLev}, m_wish = MWish = #m_wish{is_double = IsDouble, count = WishCount}}) ->
    Count = var:get_var(Role, five, ?var_day_five_wish_hero_soul, 0),
    case convert_data:wish_reward(Count + 1) of
        {Loss, Gain, Rate, VipLimit} when VipLimit =< VipLev->
            NewGain = calc_double_gain(Gain, IsDouble, []),
            GL0 = format:val_to_gain(NewGain, wish),
            GL1 =
                case Loss of
                    [{_ , Num }] when Num =< 0 ->
                        [];
                    _ ->
                        format:val_to_loss(Loss, wish)
                end,
            GL = lists:flatten([GL1, GL0]),
            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of
                {false, #loss{}} ->
                    {false, ?T("钻石不足")};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    Role2 = var:set_var(Role1, five, ?var_day_five_wish_hero_soul, Count+1),
                    Role3 = Role2#role{m_wish = MWish#m_wish{is_double = ?false, count = WishCount + 1}},
                    NRole = calc_double_rate(Role3, Rate),
                    push_info(NRole),
                    log:log_gain(GL, Role, NRole, ?log_convert, util:fbin("今天~w次神格许愿,暴击情况:~w", [Count + 1, IsDouble])),
                    {ok, NRole}
            end;
        {_Loss, _Gain, _Rate, VipLimit} ->
            {false, util:fbin(?T("提升至VIP~w可增加次数"), [VipLimit])};
        _ ->
            {false, ?T("已达到每日最大许愿次数")}
    end.

%% @doc 领取奖励
-spec reward(#role{}) -> {false, bitstring()} | {ok, #role{}}.
reward(Role = #role{m_wish = MWish = #m_wish{count = WishCount}}) ->
    case WishCount >= convert_data:get_const(reward_num) of
        true ->
            Reward = convert_data:get_const(times_reward),
            Gain = format:val_to_gain(Reward, wish_reward),
            case role_gain:do_notice(Role, Gain) of
                {false, #gain{}} ->
                    {false, ?T("暂时无法获取该奖励")};
                {ok, Role1} ->
                    NewWishCount = WishCount - convert_data:get_const(reward_num),
                    Role2 = Role1#role{m_wish = MWish#m_wish{count = NewWishCount}},
                    push_info(Role2),
                    log:log_gain(Gain, Role, Role2, ?log_convert, util:fbin("领取神格许愿次数奖励,剩余许愿次数~w", [NewWishCount])),
                    {ok, Role2}
            end;
        _ ->
            {false, ?T("尚未满足领取条件")}
    end.

%% @doc 推送当前神格许愿状态
push_info(Role) ->
    Date = info(Role),
    role:pack_send(Role, 23601, Date).

%% @doc 推送当前额外兑换比例
push_ext_rate(Role) ->
    Date = info_ext_rate(Role),
    role:pack_send(Role, 23604, {Date}).

%% 神格许愿状态
info(Role = #role{m_wish = #m_wish{count = WishCount, is_double = IsDouble}}) ->
    Count = var:get_var(Role, five, ?var_day_five_wish_hero_soul, 0),
    Reward = util:if_true(WishCount >= convert_data:get_const(reward_num), ?true, ?false),
    {Reward, WishCount, IsDouble, Count}.

calc_double_rate(Role = #role{m_wish = MWish = #m_wish{}}, Rate) ->
    case util:rand_per_mille(Rate) of
        true ->
            Role#role{m_wish = MWish#m_wish{is_double = ?true}};
        _ ->
            Role
    end.

calc_double_gain([], _IsDouble, Acc) ->
    Acc;
calc_double_gain([Gain = {Id, Val}|Rest], IsDouble, Acc) ->
    NewGain =
        case IsDouble of
            ?true ->
                {Id, Val * ?boom_rate};
            _ ->
                Gain
        end,
    calc_double_gain(Rest, IsDouble, [NewGain | Acc]).

%% 计算兑换的额外奖励
calc_ext_gain(Type, Val, Role) ->
    DunList = list_pass_dun(Role),
    ExtRate = get_ext_rate(Type, DunList),
    case ExtRate =< 0 of
        false ->
            Val + util:floor(Val * ExtRate / 1000);
        _ ->
            Val
    end.

%% 已通关的副本
list_pass_dun(#role{m_dungeon = #m_dungeon{list = ModeList}}) ->
    List = [ [ [DId
        || #dungeon{id = DId, status = DStatus} <- Duns, DStatus =:= ?dun_status_finish]
        || #dun_chapter{list = Duns} <- Chapters]
        || {_Mode1, Chapters} <- ModeList],
    lists:flatten(List).

info_ext_rate(Role) ->
    DunList = list_pass_dun(Role),
    get_ext_rate([?convert_coin, ?convert_silver], [], DunList).

%% 计算当前奖励比例
get_ext_rate(Type, DunList) ->
    List = convert_data:ext_list(Type),
    ExtRate =
        case List -- (List -- DunList) of
            [] ->
                0;
            Rest = [_ | _] ->
                MaxDunId = lists:max(Rest),
                convert_data:ext_reward({Type, MaxDunId});
            _ ->
                0
        end,
    ExtRate.

get_ext_rate([], Acc, _PassDunList) ->
    Acc;
get_ext_rate([Type| Rest], Acc, PassDunList) ->
    Rate = get_ext_rate(Type, PassDunList),
    get_ext_rate(Rest, [{Type,Rate} | Acc], PassDunList).

%% @doc 推送点金兑换信息
-spec push_coin(#role{}) -> ok.
push_coin(Role = #role{m_convert = #m_convert{coin_ref_time = CoinRefTime}}) ->
    CampType = coin_camp_type(Role),
    CliList = to_coin_cli(convert_data:coin_list(CampType), CampType, Role, []),
    sys_conn:pack_send(23606, {CoinRefTime, CampType, CliList}),
    ok.
to_coin_cli([], _CampType, _Role, L) ->
    L;
to_coin_cli([Id | T], CampType, Role = #role{m_convert = #m_convert{coin_list = CoinList}}, L) ->
    Data = #{price := Price, num := Max} = convert_data:get_coin({CampType,Id}),
    Coin = calc_coin(Role, Data),
    Num = list_util:keyfind(Id, CoinList, 0),
    D = {Id, Price, Coin, Num, Max},
    to_coin_cli(T, CampType, Role, [D | L]).


%% @doc 点金兑换处理
-spec buy_coin(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
buy_coin(Role = #role{m_convert = MConvert = #m_convert{coin_ref_time = RefTime, coin_list = CoinList}, m_vip = #m_vip{lev = VipLev}}, Id) ->
    CampType = coin_camp_type(Role),
    Num = list_util:keyfind(Id, CoinList, 0),
    case convert_data:get_coin({CampType,Id}) of 
        #{num := Max} when Num >= Max ->
            {false, ?T("本类型点金次数已用完")};
        Data = #{price := Price} ->
            Coin = calc_coin(Role, Data),
            VipCoin = case convert_data:coin_vip(VipLev) of 
                0 -> 0;
                Ratio -> round(Coin * Ratio / 1000) 
            end,
            GainVal = Coin + VipCoin,
            Loss = format:val_to_loss([{gold, Price}], buy_coin),
            Gain = format:val_to_gain([{?assets_coin, GainVal}], buy_coin),
            GL = Loss ++ Gain,
            case role_gain:do(Role, GL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    Msg = 
                    case VipLev > 0 of
                        true -> color:msg(?T("获得~ts(VIP~ts加成)"), [{item,{1,GainVal}},{binary,VipLev}]);
                        _ -> color:msg(?T("获得~ts"), [{item,{1,GainVal}}])
                    end,
                    notice:alert(Msg),
                    NewCoinList = lists:keystore(Id, 1, CoinList, {Id, Num + 1}),
                    NRole = Role1#role{m_convert = MConvert#m_convert{coin_list = NewCoinList}},
                    log:log_gain(GL, Role, NRole, ?LS("点金处理"), util:fbin("id:~w,ref_time:~w", [Id, RefTime])),
                    NRole1 = var:add_var(NRole, day, ?var_day_hd_7001_rank_coin, 1),
                    NewRole = role_trigger:fire([#evt_convert{}], NRole1),
                    push_coin(NewRole),
                    {ok, NewRole}
            end;
        _ ->
            {false, ?T("配置数据不存在")}
    end.

next_ref_time() ->
    date:next_diff(convert_data:get_const(point_gold_refresh)).

%% @doc 点金超时处理
-spec add_coin_timer(#role{}) -> #role{}.
add_coin_timer(Role = #role{m_convert = MConvert = #m_convert{coin_ref_time = 0}}) -> 
    Now = date:unixtime(),
    DiffTime = next_ref_time(),
    NewRefTime = Now + DiffTime,
    NRole = Role#role{m_convert = MConvert#m_convert{coin_ref_time = NewRefTime}},
    role_timer:set(#timer{id = coin_timer, timeout = DiffTime * 1000, times = 1, m = ?MODULE, f = apply_coin_timer}, NRole);
add_coin_timer(Role = #role{m_convert = MConvert = #m_convert{coin_ref_time = RefTime}}) -> 
    Now = date:unixtime(),
    case RefTime > Now of
        true -> %% 登录处理 刷新时间算法修改
            DiffTime = next_ref_time(),
            NewRefTime = Now + DiffTime,
            NRole = Role#role{m_convert = MConvert#m_convert{coin_ref_time = NewRefTime}},
            role_timer:set(#timer{id = coin_timer, timeout = DiffTime * 1000, times = 1, m = ?MODULE, f = apply_coin_timer}, NRole);
        _ ->
            role_timer:set(#timer{id = coin_timer, timeout = max(1, RefTime - Now) * 1000, times = 1, m = ?MODULE, f = apply_coin_timer}, Role) 
    end;
add_coin_timer(Role) ->
    Role.

%% @doc 点金超时处理
-spec apply_coin_timer(#role{}) -> {ok, #role{}}.
apply_coin_timer(Role = #role{m_convert = MConvert}) ->
    NRole = add_coin_timer(Role#role{m_convert = MConvert#m_convert{coin_ref_time = 0, coin_list = []}}),
    push_coin(NRole),
    {ok, NRole}.

%% @doc 活动类型
-spec coin_camp_type(#role{}) -> 0..1.
coin_camp_type(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7001_func_coin, ?hd_97001_func_coin, ?hd_997001_func_coin]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end.

%% @doc 计算产出值
calc_coin(Role, #{coin := Coin, time := Time}) -> 
    case dungeon:max_dun_id(Role) of
        0 -> Coin;
        DunId ->
            #dungeon_data{hook_items = HookItems} = dungeon_data:get(DunId),
            N = list_util:keyfind(?assets_coin, HookItems, 0),
            max(Coin, N * Time) 
    end.
