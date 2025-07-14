%%----------------------------------------------------
% 神器商店
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(exchange_artifact).
-export([
    notify_ref/0
    ,push/2
    ,buy/2
    ,ref/2
    ,end_time/0
]).
-include("common.hrl").
-include("role.hrl").
-include("exchange.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("log.hrl").
-include("gain.hrl").

%% @doc 通知刷新
-spec notify_ref() -> ok.
notify_ref() ->
    case sys_env:get(server_type) of
        center -> skip;
        _ ->
            role_group:pack_send(world, 13418, {}) 
    end,
    ok.

%% @doc 推送数据
-spec push(#role{}, pos_integer()) -> ok.
push(Role = #role{m_vip = #m_vip{lev = VipLev}, lev = Lev}, Type) -> 
    NeedLev = artifact_exchange_data:get_const(open_lev),
    case artifact_exchange_data:list1(Type) of 
        [_ | _] when Lev >= NeedLev ->
            Count = var:get_var(Role, five, ?var_day_five_exchange_artifact_ref),
            FreeCount = var:get_var(Role, five, ?var_day_five_exchange_artifact_ref_free),
            MaxCount = artifact_exchange_data:vip_max_num(VipLev),
            MaxFreeCount = artifact_exchange_data:vip_free(VipLev),
            case var:get_var(Role, timeout, ?var_other_exchange_artifact, []) of
                L = [_ | _] ->
                    sys_conn:pack_send(13415, {Type, Count, MaxCount, FreeCount, MaxFreeCount, L}),
                    {ok, Role};
                _ ->
                    L = do_ref(Role, Type),
                    sys_conn:pack_send(13415, {Type, Count, MaxCount, FreeCount, MaxFreeCount, L}),
                    NRole = var:set_var(Role, {timeout, end_time()}, ?var_other_exchange_artifact, L),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 购买神器
-spec buy(#role{}, tuple()) -> {false, bitstring()} | {ok, #role{}}.
buy(Role = #role{lev = Lev}, {Id, Type, _PayType}) ->
    case Lev >= artifact_exchange_data:get_const(open_lev) of 
        false ->
            {false, ?T("等级不足")};
        true ->
            {Time, L} = var:get_var(Role, timeout2, ?var_other_exchange_artifact, {0, []}),
            case lists:keyfind(Id, 1, L) of 
                false ->
                    {false, ?T("商品不存在")};
                {N, ItemBid, ItemNum, Price, ItemType, PayType, ?false, DiscountType, Discount} ->
                    GL0 = format:val_to_loss([{PayType, Price}], exchange_buy),
                    GL1 = format:val_to_gain([{ItemBid, ItemNum}], exchange_buy),
                    GL = GL0 ++ GL1,
                    case role_gain:do_notice(Role, GL) of 
                        {false, #loss{msg = _Msg}} ->
                            {false, ?T("神器之灵不足")};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            Item = {N, ItemBid, ItemNum, Price, ItemType, PayType, ?true, DiscountType, Discount},
                            NewL = lists:keyreplace(N, 1, L, Item),
                            NRole = var:set_var(Role1, {timeout, Time}, ?var_other_exchange_artifact, NewL),
                            push(NRole, Type),
                            log:log_gain(GL, Role, NRole, ?LS("神器商城"), util:fbin("神器商城购买:~w, id:~w,itemid:~w", [Type, Id, ItemBid])),
                            {ok, NRole} 
                    end;
                _ ->
                    {false, ?T("商品已购买")} 
            end 
    end.

%% @doc 刷新商店
-spec ref(#role{}, pos_integer()) ->  {false, bitstring()} | {ok, #role{}}.
ref(Role = #role{m_vip = #m_vip{lev = VipLev}, lev = Lev}, Type) ->
    NeedLev = artifact_exchange_data:get_const(open_lev),
    case artifact_exchange_data:list1(Type) of 
        [_ | _] when Lev >= NeedLev ->
            Count = var:get_var(Role, five, ?var_day_five_exchange_artifact_ref),
            FreeCount = var:get_var(Role, five, ?var_day_five_exchange_artifact_ref_free),
            MaxCount = artifact_exchange_data:vip_max_num(VipLev),
            MaxFreeCount = artifact_exchange_data:vip_free(VipLev),
            case FreeCount < MaxFreeCount of 
                _ when Count >= MaxCount ->
                    {false, ?T("今天刷新次数已达上限")};
                true ->
                    L = do_ref(Role, Type),
                    Role1 = var:set_var(Role, {timeout, end_time()}, ?var_other_exchange_artifact, L),
                    Role2 = var:set_var(Role1, five, ?var_day_five_exchange_artifact_ref_free, FreeCount + 1),
                    NRole = var:set_var(Role2, five, ?var_day_five_exchange_artifact_ref, Count + 1),
                    push(NRole, Type),
                    {ok, NRole};
                _ ->
                    GL = format:val_to_loss([artifact_exchange_data:get_const(ref_cost)], exchange_ref),
                    case role_gain:do(Role, GL) of 
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role0} ->
                            L = do_ref(Role0, Type),
                            Role1 = var:set_var(Role0, {timeout, end_time()}, ?var_other_exchange_artifact, L),
                            Role2 = var:set_var(Role1, five, ?var_day_five_exchange_artifact_ref_free, FreeCount + 1),
                            NRole = var:set_var(Role2, five, ?var_day_five_exchange_artifact_ref, Count + 1),
                            log:log_gain(GL, Role, NRole, ?LS("神器商城"), util:fbin("神器商城刷新:~w", [Type])),
                            push(NRole, Type),
                            {ok, NRole} 
                    end
            end;
        _ ->
            {false, ?T("类型非法")}
    end.

%% @doc 刷新列表
do_ref(Role, Type) ->
    do_ref_(6, Role, Type, []).
do_ref_(0, _Role, _Type, L) ->
    L;
do_ref_(N, Role = #role{lev = Lev}, Type, L) ->
    L1 = artifact_exchange_data:list1(Type),
    L1_0 = [I || I = #{pos := Pos, lv := {MinLev, MaxLev}} <- L1, N =:= Pos, MinLev =< Lev, Lev =< MaxLev],
    #{type := ItemFalg} = maps_util:rand(L1_0, pro),
    ?DEBUG("n:~w======type:~w ==>item_type:~w", [N, Type, ItemFalg]),
    L2 = artifact_exchange_data:list2({Type, ItemFalg}),
    L2_0 = [I || I = #{lv := {MinLev, MaxLev}} <- L2, MinLev =< Lev, Lev =< MaxLev],
    I = #{item := ItemBid, item_num := ItemNum, price := Price, pay_type := PayType0, item_type := ItemType} = maps_util:rand(L2_0, pro),
    {DiscountType, Discount} = maps:get(discount, I, {0, 0}),
    PayType = item_data:assets_atom2code(PayType0),
    Data = {N, ItemBid, ItemNum, Price, ItemType, PayType, ?false, DiscountType, Discount},
    do_ref_(N - 1, Role, Type, [Data | L]).

%% 超时时间
end_time() ->
    date:unixtime({next_time, artifact_exchange_data:get_const(ref_time)}).
