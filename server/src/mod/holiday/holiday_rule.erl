%%----------------------------------------------------
% 活动规则公共接口
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule).
-export([
    qry/2
    ,finish_by_val_range/4
    ,finish_by_val_eq/3
    ,finish_by_val_ge/3
    ,finish_by_acc_val_ge/3
    ,take/3
    ,take/4
    ,reward/5
    ,take_reward/3
    ,take_reward/4
    ,take_reward_step/4
    ,buy_reward/3
    ,buy_reward/4
    ,buy_reward_step/4
    ,is_gain_reward/2
    ,to_gold/3
    ,make_cfg_cond_ext/1
    ,check_cfg_conds/4
]).
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("vip.hrl").

%% 领取奖励步骤
-type take_reward_step() :: gl | take.
-type buy_reward_step() :: gl | buy.

%% 常规查询接口
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().
qry(#holiday{camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff, process_show_reward = _PShowReward}, Role) ->
    {AccVal, GetAimList} =
    case holiday_lib:get_tv_val(CampId, Bid, Role) of
        {AccVal0, L0} -> {AccVal0, L0};
        L0 -> {0, L0}
    end,
    Now = date:unixtime(),
    Fun =
    fun({Aim, Items, AimStr}) ->
            Status =
            case lists:keyfind(Aim, 1, GetAimList) of
                {_, S} -> S;
                false -> ?holiday_status_not
            end,
            {Aim, ?l2b(AimStr), Status, holiday_lib:to_client_item(Items), []};
       (I) ->
            ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
            {0, <<>>, 0, [], []}
    end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), AccVal, RewardData, ItemEff, [], CliReward, RankList}.

%% 范围内值达到条件
finish_by_val_range(Min, Max, Holiday, Role) when Min =< Max ->
    {ok, NRole} = finish_by_val_eq(Min, Holiday, Role),
    finish_by_val_range(Min + 1, Max, Holiday, NRole);
finish_by_val_range(_Min, _Max, _Holiday, Role) ->
    {ok, Role}.

%% @doc 等于指定值达到条件
-spec finish_by_val_eq(integer(), #holiday{}, #role{}) -> {ok, #role{}}.
finish_by_val_eq(Val, Holiday = #holiday{camp_id = CampId, bid = Bid, reward = Reward}, Role) ->
    case lists:keyfind(Val, 1, Reward) of
        I when is_tuple(I) ->
            Aim = element(1, I),
            GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
            case lists:keyfind(Aim, 1, GetAimList) of
                {_, ?holiday_status_act} -> {ok, Role};
                {_, ?holiday_status_after} -> {ok, Role};
                _ ->
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, ?holiday_status_act}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NRole = holiday_lib:set_tv_val(CampId, Role, NewGetAimList, ExpireSec),
                    holiday:push_bid_can_reward(NRole, Bid),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 大于指定值达到条件
-spec finish_by_val_ge(integer(), #holiday{}, #role{}) -> {ok, #role{}}.
finish_by_val_ge(Val, Holiday = #holiday{camp_id = CampId, bid = Bid, reward = Reward}, Role) ->
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
    fun(I, {Flag, L}) ->
            Aim = element(1, I),
            case lists:keyfind(Aim, 1, GetAimList) of
                false when Val >= Aim -> {true, [{Aim, ?holiday_status_act} | L]};
                _ -> {Flag, L}
            end
    end,
    case lists:foldl(Fun, {false, []}, Reward) of
        {true, NewGetAimList} ->
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, NewGetAimList, ExpireSec),
            holiday:push_bid_can_reward(NRole, Bid),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% @doc 累计值大于指定值达到条件
-spec finish_by_acc_val_ge(integer(), #holiday{}, #role{}) -> {ok, #role{}}.
finish_by_acc_val_ge(Val, Holiday = #holiday{camp_id = CampId, bid = Bid, reward = Reward}, Role) ->
    {AccVal0, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    AccVal = AccVal0 + Val,
    Fun =
    fun(I, L) ->
            Aim = element(1, I),
            case lists:keyfind(Aim, 1, GetAimList) of
                false when AccVal >= Aim -> [{Aim, ?holiday_status_act} | L];
                false -> L;
                Temp -> [Temp|L]
            end
    end,
    NewGetAimList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
    holiday:push_bid_can_reward(NRole, Bid),
    {ok, NRole}.

%% @doc 常规奖励领取接口
-spec take(#holiday{}, #role{}, pos_integer()) -> {error, binary()} | {ok, binary(), #role{}}.
take(Holiday, Role, Aim) ->
    take(Holiday, Role, Aim, #{}).

-spec take(#holiday{}, #role{}, pos_integer(), map()) -> {error, binary()} | {ok, binary(), #role{}}.
take(Holiday = #holiday{reward = Reward}, Role, Aim, Args) ->
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, Items, _AimStr} ->
            reward(Holiday, Role, Aim, Items, Args);
        {Aim, _, Items, _AimStr} ->
            reward(Holiday, Role, Aim, Items, Args);
        _ ->
            {error, ?T("没有对应奖励配置")}
    end.

%% @doc 活动发奖励
-spec reward(#holiday{}, #role{}, pos_integer(), list(), map()) -> {error, binary()} | {ok, binary(), #role{}}.
reward(Holiday = #holiday{camp_id = CampId, bid = Bid}, Role, Aim, Items, Args) ->
    case holiday_lib:get_tv_val(CampId, Bid, Role) of
        {AccVal, GetAimList} ->
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, ?holiday_status_act} ->
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, ?holiday_status_after}),
                    NewArgs = Args#{aim => Aim, gain => Items, tv_val => {val, {AccVal, NewGetAimList}}},
                    take_reward(Role, Holiday, NewArgs);
                {Aim, ?holiday_status_after} ->
                    {error, ?T("您已领取过该奖励了")};
                _ ->
                    {error, ?T("未满足领取奖励条件")}
            end;
        GetAimList ->
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, ?holiday_status_act} ->
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, ?holiday_status_after}),
                    Args = #{aim => Aim, gain => Items, tv_val => {val, NewGetAimList}},
                    take_reward(Role, Holiday, Args);
                {Aim, ?holiday_status_after} ->
                    {error, ?T("您已领取过该奖励了")};
                _ ->
                    {error, ?T("未满足领取奖励条件")}
            end
    end.

%% @doc 领取活动奖励
-spec take_reward(#role{}, #holiday{}, map()) -> {ok, binary(), #role{}} | {error, binary()}.
take_reward(Role, Holiday, Args) ->
    take_reward(Role, Holiday, Args, [gl, take]).

-spec take_reward(#role{}, #holiday{}, map(), Steps) -> {ok, binary(), #role{}} | {error, binary()} when
        Steps :: [Step] | [],
        Step :: take_reward_step().
take_reward(Role, Holiday, Args, Steps) ->
    case take_reward_step(Role, Holiday, Args, Steps) of
        {ok, NewArgs, NRole} ->
            Msg = maps:get(gl_msg, NewArgs, <<>>),
            {ok, Msg, NRole};
        {error, Msg} ->
            {error, Msg}
    end.

%% @doc 领取活动奖励步骤
-spec take_reward_step(#role{}, #holiday{}, map(), Steps) -> {ok, map(), #role{}} | {error, binary()} when
        Steps :: [Step] | [],
        Step :: take_reward_step().
take_reward_step(Role, _Holiday, Args, []) ->
    {ok, Args, Role};
take_reward_step(Role, Holiday = #holiday{camp_id = CampId, bid = Bid}, Args, [Step | Rest]) ->
    case take_reward_step(Role, Holiday, Args, Step) of
        {ok, NRole} ->
            take_reward_step(NRole, Holiday, Args, Rest);
        {ok, NArgs, NRole} ->
            take_reward_step(NRole, Holiday, NArgs, Rest);
        {error, Msg} ->
            {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取[Bid:~w][CampId:~w]活动[Step:~w]奖励Err:~w", [Role#role.name, Bid, CampId, Step, Err]),
            {error, ?T("领取活动奖励过程错误")}
    end;
take_reward_step(Role, Holiday = #holiday{camp_id = CampId, bid = Bid}, Args = #{aim := Aim}, Step = gl) ->
    Loss = format:val_to_loss(maps:get(loss, Args, []), del_holiday),
    Gains = format:val_to_gain(maps:get(gain, Args, []), make_holiday),
    GL = Loss ++ Gains,
    case role_gain:do(Role, GL, #gain_loss_opts{}) of
        {ok, NRole, NGlOpts = #gain_loss_opts{return_gl = NewGL}} ->
            NewArgs = case maps:get(is_notice_msg, Args, false) of
                          pass -> pass;
                          true ->
                              Msg = format:gain_text(NewGL, NRole),
                              Args#{gl_msg => Msg};
                          _ ->
                              role_gain:gain_notice(NRole, NGlOpts, #gain_loss_opts{}),
                              Args
                      end,
            log_reward(Role, NRole, Holiday, Aim, NewGL, Args),
            {ok, NewArgs, NRole};
        {false, #gain{msg = Msg}} -> {error, Msg};
        {false, #loss{msg = Msg}} -> {error, Msg};
        Err ->
            ?ERR("[~ts]处理的活动[Bid:~w][CampId:~w]流程[Step:~w]错误:~w", [Role#role.name, Bid, CampId, Step, Err]),
            {error, ?T("活动损益操作有误")}
    end;
take_reward_step(Role, Holiday = #holiday{camp_id = CampId, bid = Bid}, Args, take) ->
    case handle_tv_val(Role, Holiday, Args) of
        ok ->
            ?DEBUG("[~ts]领取活动[Bid:~w][CampId:~w]奖励[Aim:~w]", [Role#role.name, Bid, CampId, maps:get(aim, Args, 0)]),
            holiday:push_bid_can_reward(Role, Bid),
            holiday_ico:push_ico(Role, Holiday),
            {ok, Role};
        {ok, TvVal} ->
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole = holiday_lib:set_tv_val(CampId, Role, TvVal, ExpireSec),
            ?DEBUG("[~ts]领取活动[Bid:~w][CampId:~w]奖励[Aim:~w][timeout:~w]", [Role#role.name, Bid, CampId, maps:get(aim, Args, 0), ExpireSec]),
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_ico:push_ico(NewRole, Holiday),
            {ok, NewRole};
        {error, Msg} ->
            {error, Msg}
    end;
take_reward_step(Role, #holiday{bid = Bid, camp_id = CampId}, Args, Step) ->
    ?ERR("[~ts]未处理的活动[Bid:~w][CampId:~w]领取流程[Step:~w][Args:~w]", [Role#role.name, Bid, CampId, Step, Args]),
    {error, ?T("未知的领取奖励流程")}.

%% @doc 购买活动奖励（直购）
-spec buy_reward(#role{}, #holiday{}, map()) -> {ok, #role{}, map()}.
buy_reward(Role, Holiday, Args) ->
    buy_reward(Role, Holiday, Args, [gl, buy]).

-spec buy_reward(#role{}, #holiday{}, map(), Steps) -> {ok, #role{}, map()} when
        Steps :: [Step] | [],
        Step :: buy_reward_step().
buy_reward(Role, Holiday, Args, Steps) ->
    case buy_reward_step(Role, Holiday, Args, Steps) of
        {ok, NRole, NewArgs} ->
            {ok, NRole, NewArgs};
        {error, _Msg} ->
            {ok, Role, Args}
    end.

%% @doc 购买活动奖励（直购）步骤
-spec buy_reward_step(#role{}, #holiday{}, map(), Steps) -> {ok, #role{}, map()} | {error, binary()} when
        Steps :: [Step] | [],
        Step :: buy_reward_step().
buy_reward_step(Role, _Holiday, Args, []) ->
    {ok, Role, Args};
buy_reward_step(Role, Holiday = #holiday{camp_id = CampId, bid = Bid}, Args, [Step | Rest]) ->
    case buy_reward_step(Role, Holiday, Args, Step) of
        {ok, NRole, NArgs} ->
            buy_reward_step(NRole, Holiday, NArgs, Rest);
        {error, Msg} ->
            {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取[Bid:~w][CampId:~w]活动[Step:~w]奖励Err:~w", [Role#role.name, Bid, CampId, Step, Err]),
            {error, ?T("领取活动奖励过程错误")}
    end;
buy_reward_step(Role, Holiday = #holiday{camp_id = CampId, bid = Bid}, Args = #{aim := Aim}, gl) ->
    GainValL = maps:get(gain, Args, []),
    Gains = format:val_to_gain(GainValL, make_holiday),
    case role_gain:do(Role, Gains, #gain_loss_opts{}) of
        {ok, NRole, NGlOpts = #gain_loss_opts{return_gl = NewGL}} ->
            NewArgs = case maps:get(is_notice_msg, Args, false) of
                          pass -> pass;
                          true ->
                              Msg = format:gain_text(NewGL, NRole),
                              Args#{gl_msg => Msg};
                          _ ->
                              role_gain:gain_notice(NRole, NGlOpts, #gain_loss_opts{}),
                              Args
                      end,
            log_reward(Role, NRole, Holiday, Aim, NewGL, Args),
            {ok, NRole, NewArgs};
        _Err ->
            Title = ?T("活动奖励"),
            Subject = ?T("以下是您直购活动的奖励，请查收！"),
            Remark = util:fbin("背包已满，邮件发放直购活动奖励Bid:~w,CampId:~w,Aim:~w", [Bid, CampId, Aim]),
            {Assets, Items} = format:split_assets_items(GainValL),
            {ok, NRole} = mail:add(Role, {Title, Subject, Assets, Items, Remark}),
            {ok, NRole, Args}
    end;
buy_reward_step(Role, Holiday = #holiday{camp_id = CampId, bid = Bid}, Args = #{aim := Aim}, buy) ->
    case handle_tv_val(Role, Holiday, Args) of
        ok ->                                   % 不应该出现未保存活动数据的情况
            ?ERR("[~ts]活动[Bid:~w][CampId:~w]直购[Aim:~w]不应该出现未保存活动数据的情况", [Role#role.name, Bid, CampId, Aim]),
            {ok, Role, Args};
        {ok, TvVal} ->
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            TvRole = holiday_lib:set_tv_val(CampId, Role, TvVal, ExpireSec),
            NewRole = fire_evt_pay_acc(TvRole, maps:get(opt, Args, #{}), Holiday),
            ?DEBUG("[~ts]直购活动[Bid:~w][CampId:~w]奖励[Aim:~w][timeout:~w]", [Role#role.name, Bid, CampId, Aim, ExpireSec]),
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            holiday_ico:push_ico(NewRole, Holiday),
            {ok, NewRole, Args};
        {error, Msg} ->
            {error, Msg}
    end;
buy_reward_step(Role, #holiday{bid = Bid, camp_id = CampId}, Args, Step) ->
    ?ERR("[~ts]未处理的直购活动[Bid:~w][CampId:~w]领取流程[Step:~w][Args:~w]", [Role#role.name, Bid, CampId, Step, Args]),
    {error, ?T("未知的直购奖励流程")}.

%% @doc 直接转换成相关钻石
-spec to_gold(#role{}, map(), #holiday{}) -> {ok, #role{}, map()}.
to_gold(Role, Opt, #holiday{bid = Bid, camp_id = CampId}) ->
    {ok, NewRole, Opt} = charge_lib:to_gold(Role, Opt, #{holiday_bid => Bid, holiday_id => CampId}),
    {ok, NewRole, Opt}.

%% @doc 是否已领取完奖励
-spec is_gain_reward(#role{}, #holiday{}) -> boolean().
is_gain_reward(Role, #holiday{reward = [{_PackageId, Reward}], bid = Bid, camp_id = CampId, tbid = Tbid}) when Tbid =:= ?hd_1003_charge_invest orelse Tbid =:= ?hd_1008_charge_fund->
    GetAimList = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                     List when is_list(List) -> List;
                     {_Acc, List} when is_list(List) -> List;
                     Err ->
                         ?ERR("[~ts]判断是否已领取完奖励错误:~w", [Role#role.name, Err]),
                         []
                 end,
    Fun = fun(Term) when is_tuple(Term) ->
        Aim = element(1, Term),
        case lists:keyfind(Aim, 1, GetAimList) of
            {Aim, ?holiday_status_after} ->
                true;
            _ -> false
        end;
        (_) -> false
          end,
    lists:all(Fun, Reward);
is_gain_reward(Role, #holiday{reward = Reward, bid = Bid, camp_id = CampId, tbid = TBid})
    when TBid =:= ?hd_1014_charge_sale_star orelse TBid =:= ?hd_1015_charge_sale orelse TBid =:= ?hd_1016_charge_sale orelse TBid =:= ?hd_1017_charge_sale orelse TBid =:= ?hd_1018_charge_sale
    orelse TBid =:= ?hd_1019_charge_sale orelse TBid =:= ?hd_1020_charge_sale->
    GetAimList = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                     List when is_list(List) -> List;
                     {_Acc, List} when is_list(List) -> List;
                     Err ->
                         ?ERR("[~ts]判断是否已领取完奖励错误:~w", [Role#role.name, Err]),
                         []
                 end,
    Fun = fun(Term) when is_tuple(Term) ->
        Aim = element(1, Term),
        case lists:member(Aim, GetAimList) of
            true -> true;
            _ -> false
        end;
        (_) -> false
    end,
    lists:all(Fun, Reward);
is_gain_reward(Role, #holiday{reward = Reward, bid = Bid, camp_id = CampId, tbid = TBid})
    when TBid =:= ?hd_1046_rmb_charge_skin_special ->
    case holiday_lib:get_tv_val(CampId, Bid, Role) of
        BuyNum when is_integer(BuyNum) andalso BuyNum >= 1 -> true;
        _ -> false
    end;
is_gain_reward(Role, #holiday{reward = Reward, bid = Bid, camp_id = CampId}) ->
    GetAimList = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                     List when is_list(List) -> List;
                     {_Acc, List} when is_list(List) -> List;
                     Err ->
                         ?ERR("[~ts]判断是否已领取完奖励错误:~w", [Role#role.name, Err]),
                         []
                 end,
    Fun = fun(Term) when is_tuple(Term) ->
                  Aim = element(1, Term),
                  case lists:keyfind(Aim, 1, GetAimList) of
                      {Aim, ?holiday_status_after} ->
                          true;
                      _ -> false
                  end;
             (_) -> false
          end,
    lists:all(Fun, Reward).

%% @doc 活动配置条件列表
-spec make_cfg_cond_ext(term()) -> [{integer(), integer(), binary()}].
make_cfg_cond_ext({lev, Lev}) -> [{?holiday_ext_cond_lev, Lev, <<>>}];
make_cfg_cond_ext([]) -> [];
make_cfg_cond_ext(Conds = [_ | _]) ->
    make_cfg_cond_ext(Conds, []).
make_cfg_cond_ext([], Acc) -> Acc;
make_cfg_cond_ext([H | T], Acc) ->
    KvL = make_cfg_cond_ext(H),
    make_cfg_cond_ext(T, KvL ++ Acc).

%% @doc 检查活动配置条件
-spec check_cfg_conds(#role{}, #holiday{}, map(), term() | list()) -> ok | {false, binary()}.
check_cfg_conds(#role{lev = Lev}, _Holiday, _Args, {lev, LevCfg}) ->
    case Lev >= LevCfg of
        true -> ok;
        _ -> {false, ?T("等级不足")}
    end;
check_cfg_conds(_Role, _Holiday, _Args, []) -> ok;
check_cfg_conds(Role, Holiday, Args, [Cond | Rest]) ->
    case check_cfg_conds(Role, Holiday, Args, Cond) of
        ok -> check_cfg_conds(Role, Holiday, Args, Rest);
        {false, Msg} -> {false, Msg}
    end;
check_cfg_conds(Role, #holiday{camp_id = CampId, bid = Bid}, _Args, Unknow) ->
    ?ERR("[~ts]无法检查未知活动[CampId:~w][Bid:~w]条件:~w", [Role#role.name, CampId, Bid, Unknow]),
    {false, ?T("未知条件")}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 处理参与活动数据值
handle_tv_val(_Role, _Holiday, #{tv_val := ok}) ->
    ok;
handle_tv_val(_Role, _Holiday, #{tv_val := {val, TvVal}}) ->
    {ok, TvVal};
handle_tv_val(Role, #holiday{bid = Bid, camp_id = CampId}, Args = #{tv_val := {func, TvVal}}) ->
    Rtn = case TvVal of
              {Fun} ->
                  catch erlang:apply(Fun, []);
              {Mod, Fun, FunArgs} ->
                  catch erlang:apply(Mod, Fun, FunArgs);
              Unknow -> {unknow, Unknow}
          end,
    case Rtn of
        {ok, NTvVal} -> {ok, NTvVal};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]更新活动变量值失败[Bid:~w][CampId:~w][Args:~w][Err:~w]", [Role#role.name, Bid, CampId, Args, Err]),
            {error, ?T("更新活动变量值失败")}
    end;
handle_tv_val(Role, #holiday{bid = Bid, camp_id = CampId}, Args) ->
    ?ERR("[~ts]无法更新活动变量值[Bid:~w][CampId:~w][Args:~w]", [Role#role.name, Bid, CampId, Args]),
    {error, ?T("无法更新未知的活动变量值")}.

%% @doc 计算钻石
%% calc_gold(#{money := Money, currency_type := CurrencyType}) ->
%%     charge_lib:currency_to_gold(CurrencyType, Money);
%% calc_gold(#{gold := Gold}) ->
%%     Gold.

%% @doc 触发累充事件
fire_evt_pay_acc(Role, Opt = #{money := Money, currency_type := CurrencyType, gold := Gold}, #holiday{camp_id = CampId, bid = Bid}) ->
    case Gold > 0 of
        false ->
            CalcGold = charge_lib:currency_to_gold(CurrencyType, Money),
            role_trigger:fire(#evt_pay_acc{gold = CalcGold}, Role);
        _ ->                                    % 直购不应该还会获得蓝钻
            ?INFO("[~ts]直购活动[Bid:~w][CampId:~w]还能获得蓝钻？opt:~w", [Role#role.name, Bid, CampId, Opt]),
            Role
    end;
fire_evt_pay_acc(Role, Opt, #holiday{bid = Bid, camp_id = CampId}) ->
    ?ERR("[~ts]直购活动[Bid:~w][CampId:~w]触发累充事件失败:~w", [Role#role.name, Bid, CampId, Opt]),
    Role.

%% @doc 记录活动日志
log_reward(Role, NRole, #holiday{tbid = ?hd_1021_accumulate_day, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_积天豪礼"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1022_rmb_charge_acc, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_累计充值"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1052_rmb_charge_acc, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_新累计充值"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1054_rmb_charge_acc, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_新累计充值2"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1023_loss_gold, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_累计消费"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1006_charge_sale, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_礼包抢购"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1008_charge_fund, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_成长基金"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1026_charge_sale, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_限时商城"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1028_rmb_charge_acc, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_累计充值2"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1035_charge_sale, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_限时商城"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1037_func_recruit, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_高级召唤豪礼"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1038_func_recruit_high, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_先知召唤豪礼"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1039_mergesrv_sale, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_合服商城"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1041_mergesrv_charge, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_合服首充"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1045_rmb_charge_acc, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_累计充值3"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1048_charge_sale, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_限时商城3"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{tbid = ?hd_1053_new_charge_sale, camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?LS("运营活动_新手礼包直购商城"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok;
log_reward(Role, NRole, #holiday{camp_id = CampId, bid = Bid}, Aim, GL, _Args) ->
    log:log_gain(GL, Role, NRole, ?log_holiday, util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
    ok.
