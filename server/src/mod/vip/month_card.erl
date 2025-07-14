%%----------------------------------------------------
%% 月卡相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(month_card).
-export([
    init/0
    ,ver/1
    ,login/1
    ,get_reward/2
    ,is_activate/2
    ,get_end_time/2
    ,flush/1
    ,push/1
    ,package_vol/1
    ,activate1/2
    ,activate2/2
    ,push_ext_reward/1
    ,get_ext_reward/1
]).
-include("common.hrl").
-include("role.hrl").
-include("month_card.hrl").
-include("charge.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("package.hrl").
-include("item.hrl").
-include("log.hrl").
-include("login.hrl").
-include("vip.hrl").

%%%===================================================================
%%% GM
%%%===================================================================
-export([gm_day/5]).

%% @doc 设月卡天数
gm_day(Role = #role{m_month_card = MMonthCard}, CardId, Day, GainNum, CardStatus) ->
    NRole =
        case CardId of
            ?charge_id_month_card1 ->
                Role#role{m_month_card = MMonthCard#m_month_card{card1_end_time = date:unixtime(zero) + ?day_s(Day), card1_gain = GainNum, card1_status = CardStatus}};
            ?charge_id_month_card2 ->
                Role#role{m_month_card = MMonthCard#m_month_card{card2_end_time = date:unixtime(zero) + ?day_s(Day), card2_gain = GainNum, card2_status = CardStatus}};
            _ ->
                Role
        end,
    push(NRole),
    {ok, NRole}.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 数据初始化
-spec init() -> #m_month_card{}.
init() -> #m_month_card{}.

%% @doc 月卡版本转换
-spec ver(tuple()) -> {ok, #m_month_card{}} | {false, bitstring()}.
ver(Data = #m_month_card{}) ->
    {ok, Data};
ver(_Data) ->
    {false, ?T("月卡版本转换失败")}.

%% @doc 登录
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role) ->
    {ok, NRole} = reward(Role, 1),
    {ok, NRole}.

%% @doc 手动领取奖励
-spec get_reward(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
get_reward(Role = #role{m_month_card = MMonthCard = #m_month_card{card1_status = Card1Status, card1_gain = GainNum}}, Id = ?charge_id_month_card1) ->
    case Card1Status of
        ?month_card_status_reward ->
            GL = format:val_to_gain(charge_data:get_const(month_card1_items), monthcard1),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NRole = Role1#role{m_month_card = MMonthCard#m_month_card{card1_status = ?month_card_status_all, card1_gain = GainNum + 1}},
                    NewRole = var:set_list_val(NRole, day, ?var_day_month_card, Id, 1),
                    log:log_gain(GL, Role, NewRole, ?LS("运营活动_至尊月卡"), util:fbin("领取至尊月卡奖励:~w", [GainNum + 1])),
                    {ok, NewRole}
            end;
        ?month_card_status_all ->
            {false, ?T("奖励已领取，请明天再来哟!")};
        _ ->
            {false, ?T("请先激活该月卡")}
    end;
get_reward(Role = #role{m_month_card = MMonthCard = #m_month_card{card2_status = Card2Status, card2_gain = GainNum}}, Id = ?charge_id_month_card2) ->
    case Card2Status of
        ?month_card_status_reward ->
            GL = format:val_to_gain(charge_data:get_const(month_card2_items), monthcard2),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NRole = Role1#role{m_month_card = MMonthCard#m_month_card{card2_status = ?month_card_status_all, card2_gain = GainNum + 1}},
                    NewRole = var:set_list_val(NRole, day, ?var_day_month_card, Id, 1),
                    log:log_gain(GL, Role, NewRole, ?LS("运营活动_荣耀月卡"), util:fbin("领取荣耀月卡奖励:~w", [GainNum + 1])),
                    {ok, NewRole}
            end;
        ?month_card_status_all ->
            {false, ?T("奖励已领取，请明天再来哟!")};
        _ ->
            {false, ?T("请先激活该月卡")}
    end;
get_reward(_, _) ->
    {false, ?T("月卡类型出错")}.

%% @doc 发放奖励 Days变量暂时没用到，但是热更防止方法找不到
reward(Role, Days) -> reward(Role, Days, [?charge_id_month_card1, ?charge_id_month_card2]).
reward(Role, _Days, []) -> {ok, Role};
reward(Role, Days, [Id | Rest]) ->
    case var:get_list_val(Role, day, ?var_day_month_card, Id, ?false) of
        ?false ->
            NRole =
                case reward_days(Role, Id) of
                    {From, To} ->
                        ?DEBUG("[~ts]发放月卡Id:~w奖励:~w", [Role#role.name, Id, {From, To}]),
                        {ok, RoleT} = reward(Role, Id, From, To),
                        RoleT;
                    _ ->
                        Role
                end,
            NRole0 = reset_status(NRole, Id),
            NewRole = var:set_list_val(NRole0, day, ?var_day_month_card, Id, 1),
            reward(NewRole, Days, Rest);
        _ ->
            reward(Role, Days, Rest)
    end.
reward(Role, Id, From, To) when To >= From andalso To > 0 ->
    {ok, MailRole} = do_reward(Role, Id, From, To),
    {ok, MailRole};
reward(Role, _Id, _From, _To) -> {ok, Role}.

do_reward(Role, Id, From, To) when To >= From ->
    {ok, NewRole} = mail(Role, Id, From),
    do_reward(NewRole, Id, From + 1, To);
do_reward(Role, _Id, _From, _To) -> {ok, Role}.

%% @doc 奖励天数
reward_days(#role{m_month_card = #m_month_card{card1_status = Card1Status, card1_gain = GainNum, card1_end_time = EndTime}}, ?charge_id_month_card1)
    when Card1Status =/= ?month_card_status_none->
    NextGainNum = GainNum + 1,
    {NextGainNum, calc_reward_days(NextGainNum, EndTime)};
reward_days(#role{m_month_card = #m_month_card{card2_status = Card2Status, card2_gain = GainNum, card2_end_time = EndTime}}, ?charge_id_month_card2)
    when Card2Status =/= ?month_card_status_none->
    NextGainNum = GainNum + 1,
    {NextGainNum, calc_reward_days(NextGainNum, EndTime)};
reward_days(_Role, _Id) -> {0, 0}.

%% @doc 计算奖励天数
calc_reward_days(_GainNum, EndTime) ->
    Now = date:unixtime(),
    case Now > EndTime of
        true ->
            ?month_card_days;
        _ ->
            RestDays = (EndTime - date:unixtime(zero)) div ?day_s,
            max(?month_card_days - RestDays, 0)
    end.

%% @doc 是否已激活指定月卡
-spec is_activate(#role{}, non_neg_integer()) -> true | false.
is_activate(Role, Type) ->
    get_end_time(Role, Type) > date:unixtime().

%% @doc 获取指定类型月卡结束时间
-spec get_end_time(#role{}, non_neg_integer()) -> non_neg_integer().
get_end_time(#role{m_month_card = #m_month_card{card1_end_time = EndTime}}, ?charge_id_month_card1) ->
    EndTime;
get_end_time(#role{m_month_card = #m_month_card{card2_end_time = EndTime}}, ?charge_id_month_card2) ->
    EndTime.

%% @doc 获取指定类型月卡状态
%%get_status(#role{m_month_card = #m_month_card{card1_status = Status}}, ?charge_id_month_card1) ->
%%    Status;
%%get_status(#role{m_month_card = #m_month_card{card2_status = Status}}, ?charge_id_month_card2) ->
%%    Status.

%% @doc 获取月卡背包格子数
-spec package_vol(#role{}) -> integer().
package_vol(_Role) -> 0.

%% @doc 月卡激活处理
-spec activate1(#role{}, #{}) -> {ok, #role{}} | {ok, #role{}, map()}.
activate1(Role = #role{name = Name, m_month_card = MMonthCard = #m_month_card{card1_end_time = EndTime, card1_num = Card1Num, card1_status = Status}}, #{money := Money}) ->
    Now = date:unixtime(),
    NewCard1Num = util:round(Card1Num + Money),
    Type = ?charge_id_month_card1,
    Card1Sum = charge_data:get_const(month_card1_sun),
    case Now >= EndTime andalso NewCard1Num >= Card1Sum andalso Status =:= ?month_card_status_none of
        true ->                                % 已过期
            NewEndTime = date:unixtime(zero) + ?day_s(?month_card_days),
            NRole = Role#role{m_month_card = MMonthCard#m_month_card{card1_num = 0, card1_end_time = NewEndTime, card1_status = ?month_card_status_reward}},
            NewRole = role_trigger:fire(#evt_month_card{type = Type}, NRole),
            push(NewRole),
            push_ext_reward(NewRole),
            notice:broadcast(rumor_left_top, util:fbin(?T("~ts激活了<div fontcolor=#c26706>至尊月卡</div>，每日登录可免费领取<div fontcolor=#c26706>200钻石</div>，英雄升星指日可待喽！~ts"),
                [color:format({role, Name}), color:format({href,{?click_type_manth_card, green, [], ?T("【我要激活】")}})])),
            month_fund:push_change_fund_status(NewRole),
            NewRole2 = welfare:fire(NewRole),
            {ok, NewRole2};
        _ ->
            case Status =:= ?month_card_status_none of
                true ->
                    {ok, Role#role{m_month_card = MMonthCard#m_month_card{card1_num = NewCard1Num}}};
                _ ->
                    {ok, Role#role{m_month_card = MMonthCard#m_month_card{card1_num = 0}}}
            end
    end.

-spec activate2(#role{}, #{}) -> {ok, #role{}} | {ok, #role{}, map()}.
activate2(Role = #role{name = Name, m_month_card = MMonthCard = #m_month_card{card2_end_time = EndTime, card2_num = Card2Num, card2_status = Status}}, #{money := Money}) ->
    Now = date:unixtime(),
    NewCard2Num = util:round(Card2Num + Money),
    Type = ?charge_id_month_card2,
    Card2Sum = charge_data:get_const(month_card2_sun),
    case Now >= EndTime andalso NewCard2Num >= Card2Sum andalso Status =:= ?month_card_status_none of
        true ->                                % 已过期
            NewEndTime = date:unixtime(zero) + ?day_s(?month_card_days),
            NRole = Role#role{m_month_card = MMonthCard#m_month_card{card2_num = 0, card2_end_time = NewEndTime, card2_status = ?month_card_status_reward}},
            NewRole = role_trigger:fire(#evt_month_card{type = Type}, NRole),
            push(NewRole),
            notice:broadcast(rumor_left_top, util:fbin(?T("~ts激活了<div fontcolor=#c26706>荣耀月卡</div>，每日登录可免费领取<div fontcolor=#c26706>120钻石</div>，实力提升快人一步！~ts"),
                [color:format({role, Name}), color:format({href,{?click_type_manth_card, green, [], ?T("【我要激活】")}})])),
            NewRole2 = welfare:fire(NewRole),
            {ok, NewRole2};
        _ ->
            case Status =:= ?month_card_status_none of
                true ->
                    {ok, Role#role{m_month_card = MMonthCard#m_month_card{card2_num = NewCard2Num}}};
                _ ->
                    {ok, Role#role{m_month_card = MMonthCard#m_month_card{card2_num = 0}}}
            end
    end.

%% @doc 0点更新
-spec flush(#role{}) -> ok | {ok, #role{}}.
flush(Role = #role{m_month_card = #m_month_card{card1_end_time = Card1EndTime, card2_end_time = Card2EndTime}}) when Card1EndTime > 0 orelse Card2EndTime > 0 ->
    {ok, RewardRole = #role{m_month_card = MMonthCard}} = reward(Role, 1),
    Now = date:unixtime(),
    {Flag1, NewCard1EndTime} =
    case Now >= Card1EndTime andalso Card1EndTime > 0 of
        true -> {true, 0};
        _ -> {false, Card1EndTime}
    end,
    {Flag2, NewCard2EndTime} =
    case Now >= Card2EndTime andalso Card2EndTime > 0 of
        true -> {true, 0};
        _ -> {false, Card2EndTime}
    end,
    case Flag1 =:= true orelse Flag2 =:= true of
        true -> mail:send(Role#role.id, {?T("月卡过期通知"), ?T("亲爱的冒险者大人，您的月卡已经过期，需在充值界面中充值后才能重新激活月卡"), [], [], ?mail_remark_month_card});
        _ -> skip
    end,
    NewMMonthCard =  MMonthCard#m_month_card{card1_end_time = NewCard1EndTime, card2_end_time = NewCard2EndTime},
    NRole = RewardRole#role{m_month_card = NewMMonthCard},
    push(NRole),
    {ok, NRole};
flush(_Role) ->
    ok.

%% @doc 推送月卡信息
-spec push(#role{}) -> ok.
push(#role{m_month_card = #m_month_card{card1_status = Card1Status, card1_end_time = Card1EndTime, card1_gain = Card1Gain, card1_num = Num1, card2_status = Card2Status, card2_end_time = Card2EndTime, card2_gain = Card2Gain, card2_num = Num2}}) ->
    sys_conn:pack_send(16705, {Card1Status, Card1EndTime, Card1Gain, Num1, Card2Status, Card2EndTime, Card2Gain, Num2}),
    ok.

reset_status(Role = #role{m_month_card = MMonthCard = #m_month_card{card1_end_time = Card1EndTime, card1_gain = Gain1, card1_num = Card1Num, card2_end_time = Card2EndTime, card2_gain = Gain2, card2_num = Card2Num}}, ChargeId) ->
    Now = date:unixtime(),
    NewMMonthCard=
        case ChargeId of
            ?charge_id_month_card1 ->
                {NewCard1Num, NewGain1, NewStatus} =
                    case Now >= Card1EndTime of
                        true -> {Card1Num, 0, ?month_card_status_none};
                        false -> {0, Gain1, ?month_card_status_reward}
                    end,
                MMonthCard#m_month_card{card1_num = NewCard1Num, card1_gain = NewGain1, card1_status = NewStatus};
            ?charge_id_month_card2 ->
                {NewCard2Num, NewGain2, NewStatus} =
                    case Now >= Card2EndTime of
                        true -> {Card2Num, 0, ?month_card_status_none};
                        false -> {0, Gain2, ?month_card_status_reward}
                    end,
                MMonthCard#m_month_card{card2_num = NewCard2Num, card2_gain = NewGain2, card2_status = NewStatus}
        end,
    Role#role{m_month_card = NewMMonthCard}.

%% @doc 发放邮件奖励
mail(Role = #role{m_month_card = MMonthCard = #m_month_card{card1_gain = Gain1, card2_gain = Gain2}}, ChargeId, Num) ->
    Name = util:if_true(ChargeId =:= ?charge_id_month_card1, ?T("至尊月卡"), ?T("荣耀月卡")),
    {NewMMonthCard, Rewards} =
        case ChargeId of
            ?charge_id_month_card1 ->
                NewGain1 = Gain1 + 1,
                {MMonthCard#m_month_card{card1_num = 0, card1_gain = NewGain1}, charge_data:get_const(month_card1_items)};
            ?charge_id_month_card2 ->
                NewGain2 = Gain2 + 1,
                {MMonthCard#m_month_card{card2_num = 0, card2_gain = NewGain2}, charge_data:get_const(month_card2_items)}
        end,
    {Assets, Items} = format:split_assets_items(Rewards),
    Title = util:fbin(?T("~ts返利"), [Name]),
    Content = util:fbin(?T("亲爱的冒险者大人，您购买的~ts，第~ts天返利奖励如下："), [Name, color:string(green, Num)]),
    Remark = util:fbin(?LS("月卡=~w"), [ChargeId]),
    NRole = Role#role{m_month_card = NewMMonthCard},
    {ok, NewRole} = mail:add(NRole, {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()}),
    {ok, NewRole}.

%% 推送是否领取额外奖励
-spec push_ext_reward(#role{}) -> ok.
push_ext_reward(Role = #role{m_month_card = #m_month_card{card1_status = Status}}) ->
    case Status =:= ?month_card_status_none of
        true -> sys_conn:pack_send(16707, {0});
        _ ->
            IsGain = var:get_var(Role, day, ?var_day_month_card_ext_reward, 1),
            sys_conn:pack_send(16707, {IsGain})
    end,
    ok.

%% 领取月卡额外奖励
-spec get_ext_reward(#role{}) -> {false, bitstring()} | {ok, #role{}}.
get_ext_reward(Role = #role{m_month_card = #m_month_card{card1_status = Status}, m_vip = #m_vip{lev = VipLev}}) ->
    case Status =:= ?month_card_status_none of
        true -> {false, ?T("请先激活至尊月卡")};
        _ ->
            IsGain = var:get_var(Role, day, ?var_day_month_card_ext_reward, 1),
            case IsGain =:= 2 of
                true -> {false, ?T("今天已领取")};
                _ ->
                    Reward = charge_data:get_vip_ext({1, VipLev}),
                    GL = format:val_to_gain(Reward, month_card_ext),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole} ->
                            NewRole = var:set_var(NRole, day, ?var_day_month_card_ext_reward, 2),
                            push_ext_reward(NewRole),
                            log:log_gain(GL, Role, NewRole, ?LS("月卡额外奖励"), util:fbin("当前VIP等级:~w", [VipLev])),
                            {ok, NewRole}
                    end
            end
    end.