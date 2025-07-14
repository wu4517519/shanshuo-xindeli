%%----------------------------------------------------
% VIP相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(vip).
-export([
    init/0
    ,push/1
    ,lev_reward/2
    ,get_effect/2
    ,calc_lev/1
    ,lev/1
    ,login/1
    ,charge/2
    ,tired_charge/2
    ,push2/1
    ,gm_set_vip/3
]).
-include("common.hrl").
-include("role.hrl").
-include("vip.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("log.hrl").
-include("var.hrl").

%% gm:设vip经验 等级
gm_set_vip(Role = #role{m_vip = MVip, assets = Assets}, VipExp, VipLev) ->
    NewAssets = Assets#assets{vip_exp = VipExp},
    NewMVip = MVip#m_vip{lev = VipLev},
    {ok, Role#role{m_vip = NewMVip, assets = NewAssets}}.

%% @doc VIP信息初始化
-spec init() -> #m_vip{}.
init() -> 
    List = charge_data:list2(),
    List2 = [{Id, ?vip_tired_charge_status_none}||Id<-List],
    #m_vip{tired_charge = List2}.

%% @doc VIP信息初始化
-spec login(#role{}) -> #m_vip{}.
login(Role = #role{lev = _Lev, m_vip = MVip = #m_vip{tired_charge = TiredCharge}, assets = #assets{vip_exp = VipExp}}) ->
    List = charge_data:list2(),
    NewTiredCharge = do_ref(List, TiredCharge, VipExp, []),
    ?DEBUG("===旧数据:~w   新数据:~w  表数据:~w   ", [TiredCharge, NewTiredCharge, List]),
    NewVip = MVip#m_vip{tired_charge = NewTiredCharge},
    NRole = Role#role{m_vip = NewVip},
%%    NRole = case Lev >= vip_data:get_const(vip_hide_lev) of
%%                true -> Role1;
%%                _ -> var:set_var(Role1, other, ?var_other_is_show_vip, 0)
%%            end,
    {ok, NRole}.

do_ref([], _TiredCharge, _VipExp, L) ->
    L;
do_ref([Id|List], TiredCharge, VipExp, L) ->
    
    case lists:keyfind(Id, 1, TiredCharge) of
        {Id, Status} when Status=/=?vip_tired_charge_status_none ->
            do_ref(List, TiredCharge, VipExp, [{Id, Status}|L]);
        _ ->
            Limit = charge_data:get_limit_charge(Id),
            Status2 = util:if_true(Limit>VipExp, ?vip_tired_charge_status_none, ?vip_tired_charge_status_reward),
            do_ref(List, TiredCharge, VipExp, [{Id, Status2}|L])
    end.

%% @doc VIP推送信息
-spec push(#role{}) -> ok.
push(#role{m_vip = #m_vip{lev_reward = LevReward}}) ->
    sys_conn:pack_send(16710, {LevReward}),
    ok.

%% @doc 获取VIP等级
lev(#role{m_vip = #m_vip{lev = Lev}}) ->
    Lev.

%% @doc 重新计算VIP等级
-spec calc_lev(#role{}) -> #role{}.
calc_lev(Role = #role{m_vip = MVip = #m_vip{lev = VipLev}, assets = #assets{vip_exp = VipExp}}) ->
    case vip_data:get({normal, VipLev + 1}) of
        #vip_data{gold = Gold, ext_reward = ExtReward} when VipExp >= Gold ->
            NRole = Role#role{m_vip = MVip#m_vip{lev = VipLev + 1}},
            GL = format:val_to_gain(ExtReward, vip_ext_reward),
            NewRole = case role_gain:do_notice(NRole, GL) of
                          {ok, NRole1} -> NRole1;
                          _ -> NRole
            end,
            charge_misc:push_day_gift_open(VipLev + 1),
            log:log_gain(GL, Role, NewRole, ?LS("VIP额外奖励"), util:fbin("VIP额外奖励lev:~w",  [VipLev + 1])),
            calc_lev(NewRole);
        _ -> Role
    end.

%% @doc 领取等级奖励
-spec lev_reward(#role{}, Lev::pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
lev_reward(Role = #role{m_vip = MVip = #m_vip{lev = VipLev, lev_reward = Reward}}, GetLev) when GetLev =< VipLev ->
    case vip_data:get({normal,GetLev}) of
        #vip_data{items = Items = [_ | _], price = Price} ->
            case lists:member(GetLev, Reward) of
                true ->
                    {false, ?T("已购买过该礼包")};
                false ->
                    GL0 = format:val_to_gain(Items, vip_lev_reward),
                    GL1 =
                    case Price of
                        [{_ , Num }] when Num =< 0 ->
                            #loss{label = gold, val = 0};
                        _ ->
                            format:val_to_loss(Price, vip_lev_reward)
                    end,
                    GL = lists:flatten([GL1, GL0]),
                    case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                        {false, #loss{msg = Msg}} ->
                            {false, ?T("钻石不足")};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NRole = Role1#role{m_vip = MVip#m_vip{lev_reward = [GetLev|Reward]}},
                            log:log_gain(GL, Role, NRole, ?log_vip_lev, util:fbin("领取等级奖励lev:~w", [GetLev])),
                            push(NRole),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("VIP奖励数据不存在")}
    end;
lev_reward(_Role, _Vip) ->
    {false, ?T("VIP等级不足")}.

%% @doc 获取效果信息
-spec get_effect(#role{}|pos_integer(), atom()) -> any().
get_effect(#role{m_vip = #m_vip{lev = VipLev}}, Label) ->
    get_effect(VipLev, Label);
get_effect(VipLev, Label) ->
    case vip_data:get_effect({Label, VipLev}) of
        #vip_effect_data{val = Val} -> Val;
        _ -> 0
    end.

%% @doc 推送累充奖励信息
-spec push2(#role{}) -> ok.
push2(#role{m_vip = #m_vip{tired_charge = Reward}, assets = #assets{vip_exp = VipExp}}) ->
    sys_conn:pack_send(16712, {VipExp, Reward}),
    ok.
%% @doc 领取累充奖励
tired_charge(Role = #role{m_vip = MVip = #m_vip{tired_charge = LevReward}}, Id) ->
    case lists:keyfind(Id, 1, LevReward) of
        {_Id, ?vip_tired_charge_status_reward} ->
            case charge_data:get_award(Id) of
                undefined ->
                    {false, ?T("参数错误, 未知的奖励id"), LevReward};
                Items ->
                    GL = format:val_to_gain(Items, vip_lev_reward),
                    case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg, LevReward};
                        {ok, Role1} ->
                            NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?vip_tired_charge_status_gain}),
                            NRole = Role1#role{m_vip = MVip#m_vip{tired_charge = NewLevReward}},
                            log:log_gain(GL, Role, NRole, ?log_vip_lev, util:fbin("领取累充奖励lev:~w", [Id])),
                            push2(NRole),
                            {ok, NRole, NewLevReward}
                    end
            end;
        {_Id, ?vip_tired_charge_status_gain} ->
           {false, ?T("已领取"), LevReward};
        _ ->
            {false, ?T("未达到领取条件"), LevReward}
    end.

%% @doc 有充值 判断累充奖励状态
-spec charge(#role{}, #role{}) -> {ok, #role{}}.
charge(Role = #role{m_vip = MVip = #m_vip{tired_charge = TiredCharge}, assets = #assets{vip_exp = VipExp}}, _Opt) ->
    List = charge_data:list2(),
    NewTiredCharge = do_ref(List, TiredCharge, VipExp, []),
    NewVip = MVip#m_vip{tired_charge = NewTiredCharge},
    NewRole = Role#role{m_vip = NewVip},
    push2(NewRole),
    {ok, NewRole}.
