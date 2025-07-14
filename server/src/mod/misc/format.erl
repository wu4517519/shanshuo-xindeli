%%----------------------------------------------------
%% 格式转换处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(format).
-export([
         val_to_gain/2
         , val_to_loss/2
         , gain_to_val/1
         , gain_to_val/2
         , item_to_val/1
         , gain_text/2
         , gain_text/3
         , num/1
         , sec/1
         , to_assets/1
         , to_items/2
         , split_assets_items/1
         , gain_to_items_assets/1
         , split_exp_and_other/1
         , gain_to_cli_drop/1
         , item_split_by_overlap/1
    ]).

%% Headers
-include("common.hrl").
-include("gain.hrl").
-include("role.hrl").
-include("item.hrl").
-include("game_assets.hrl").

%% Marcos
-define(gain_tag, ?T("获得")).
-define(loss_tag, ?T("消耗")).
-define(default_gain_tag(Text), case Text of <<>> -> ?gain_tag; _ -> Text end).
-define(default_loss_tag(Text), case Text of <<>> -> ?loss_tag; _ -> Text end).
-define(format_gain_text, ?BS("~ts~ts", [color:format({assets, Label}), color:string(green, Val)])).
-define(format_loss_text, ?BS("~ts~ts", [color:format({assets, Label}), color:string(red, Val)])).

%%%===================================================================
%%% API
%%%===================================================================

%% 数字格式化
num(N) when N > 10000 ->
    N1 = N div 10000,
    N2 = N rem 10000 div 100,
    case N2 > 0 of
        true -> util:fbin(?T("~w.~w万"), [N1, N2]);
        _ -> util:fbin(?T("~w万"), [N1])
    end;
num(N) -> util:to_binary(N).

%% 时间格式
sec(Sec) when Sec >= 86400 -> util:fbin(?T("~w天"), [Sec div 86400]);
sec(Sec) when Sec >= 3600 -> util:fbin(?T("~w小时"), [Sec div 3600]);
sec(Sec) when Sec >= 60 -> util:fbin(?T("~w分"), [Sec div 60]);
sec(Sec) -> util:fbin(?T("~w秒"), [Sec]).

%% @doc 值转换成#gain{}
-spec val_to_gain(list(), atom() | #gain{}) -> GL :: list().
val_to_gain(List, Flag) when is_atom(Flag) ->
    do_val_to_gain(List, #gain{flag = Flag}, []);
val_to_gain(List, Gain) ->
    do_val_to_gain(List, Gain, []).
do_val_to_gain([], _Gain, GL) ->
    GL;
do_val_to_gain([{?partner_gain_id, _, PartnerBid} | T], Gain, GL) when is_integer(PartnerBid) ->
    do_val_to_gain(T, Gain, [Gain#gain{label = partner, val = {PartnerBid, 1}} | GL]);
do_val_to_gain([{?partner_gain_id, _, {PartnerBid, PartnerLev}} | T], Gain, GL) ->
    do_val_to_gain(T, Gain, [Gain#gain{label = partner, val = {PartnerBid, PartnerLev}} | GL]);
do_val_to_gain([{_, Num} | T], Gain, GL) when Num =< 0 ->
    do_val_to_gain(T, Gain, GL);
do_val_to_gain([{_, _Bind, Num} | T], Gain, GL) when Num =< 0 ->
    do_val_to_gain(T, Gain, GL);
do_val_to_gain([{BaseId, Num} | T], Gain, GL) ->
    do_val_to_gain([{BaseId, 1, Num} | T], Gain, GL);
do_val_to_gain([{BaseId, _, Num} | T], Gain, GL) when is_atom(BaseId) ->
    do_val_to_gain(T, Gain, [Gain#gain{label = BaseId, val = Num} | GL]);
do_val_to_gain([{BaseId, Bind, Num} | T], Gain, GL) ->
    case item_data:assets_code2atom(BaseId) of
        undefined ->
            case item_data:get(BaseId) of
                #item_base{} ->
                    do_val_to_gain(T, Gain, [Gain#gain{label = item_base_id, val = [{BaseId, Bind, Num}]} | GL]);
                _ ->
                    ?ERR("[role_id:~w]物品[~w]不存在Flag:~w", [role:get_dict_role_info(role_id), {BaseId, Bind, Num}, Gain#gain.flag]),
                    do_val_to_gain(T, Gain, GL)
            end;
        red_gold ->
            do_val_to_gain(T, Gain, [Gain#gain{label = gold, val = Num} | GL]);
        red_gold_or_gold ->
            do_val_to_gain(T, Gain, [Gain#gain{label = gold, val = Num} | GL]);
        silver_coin ->
            do_val_to_gain(T, Gain, [Gain#gain{label = coin, val = Num} | GL]);
        Label ->
            do_val_to_gain(T, Gain, [Gain#gain{label = Label, val = Num} | GL])
    end;
do_val_to_gain([{BaseId, Bind, Num, _Id} | T], Gain, GL) ->
    do_val_to_gain([{BaseId, Bind, Num} | T], Gain, GL);
do_val_to_gain([Item | T], Gain, GL) when is_record(Item, item)->
    do_val_to_gain(T, Gain, [Gain#gain{label = items, val = [Item]} | GL]).

-spec val_to_loss(list(), atom()|#loss{}) -> GL :: list().
val_to_loss(List, Flag) when is_atom(Flag) ->
    do_val_to_loss(List, #loss{flag = Flag}, []);
val_to_loss(List, Loss) ->
    do_val_to_loss(List, Loss, []).
do_val_to_loss([], _Loss, GL) ->
    GL;
do_val_to_loss([{_, Num} | T], Loss, GL) when Num =< 0 ->
    do_val_to_loss(T, Loss, GL);
do_val_to_loss([{_, _Bind, Num} | T], Loss, GL) when Num =< 0 ->
    do_val_to_loss(T, Loss, GL);
do_val_to_loss([{BaseId, Num} | T], Loss, GL) when is_atom(BaseId) ->
    do_val_to_loss(T, Loss, [Loss#loss{label = BaseId, val = Num} | GL]);
do_val_to_loss([{Id, Num} | T], Loss = #loss{flag = artifact_compound_item_id}, GL) when is_integer(Id) ->
    do_val_to_loss(T, Loss, [Loss#loss{label = item_id, val = [{Id, Num}]} | GL]);
do_val_to_loss([{Id, Num} | T], Loss = #loss{flag = item_expire}, GL) when is_integer(Id) ->
    do_val_to_loss(T, Loss, [Loss#loss{label = item_id, val = [{Id, Num}]} | GL]);
do_val_to_loss([{Id, Num} | T], Loss = #loss{flag = holiday_item}, GL) when is_integer(Id) ->
    do_val_to_loss(T, Loss, [Loss#loss{label = holiday_item, val = [{Id, Num}]} | GL]);
do_val_to_loss([{Id, Num} | T], Loss = #loss{flag = holy_eqm_dress_id}, GL) when is_integer(Id) ->
    do_val_to_loss(T, Loss, [Loss#loss{label = eqm_item_id, val = [{Id, Num}]} | GL]);
do_val_to_loss([{Id, Num} | T], Loss = #loss{flag = pet_item_base_id}, GL) when is_integer(Id) ->
    do_val_to_loss(T, Loss, [Loss#loss{label = pet_item_base_id, val = [{Id, Num}]} | GL]);
do_val_to_loss([{BaseId, Num} | T], Loss, GL) when is_integer(BaseId) ->
    case item_data:assets_code2atom(BaseId) of
        undefined ->
            case item_data:get(BaseId) of
                #item_base{gain_type = ?item_gain_type_to_partner_eqm} ->
                    do_val_to_loss(T, Loss, [Loss#loss{label = item_base_id_from_eqm, val = [{BaseId, Num}]} | GL]);
                #item_base{gain_type = ?item_gain_type_to_home_bag} ->
                    do_val_to_loss(T, Loss, [Loss#loss{label = item_base_id_from_home, val = [{BaseId, Num}]} | GL]);
                _ ->
                    do_val_to_loss(T, Loss, [Loss#loss{label = item_base_id, val = [{BaseId, Num}]} | GL]) 
            end;
        red_gold ->
            do_val_to_loss(T, Loss, [Loss#loss{label = gold, val = Num} | GL]);
        red_gold_or_gold ->
            do_val_to_loss(T, Loss, [Loss#loss{label = gold, val = Num} | GL]);
        silver_coin ->
            do_val_to_loss(T, Loss, [Loss#loss{label = coin, val = Num} | GL]);
        Label ->
            do_val_to_loss(T, Loss, [Loss#loss{label = Label, val = Num} | GL])
    end.

%% @doc 奖励结构转换成{BaseId, Val}
-spec gain_to_val(Gain :: #gain{}) -> Rtn :: {integer(), integer()} | [{integer(), integer()}].
-spec gain_to_val(List, Acc) -> Acc when List :: [#gain{}], Acc :: [{integer(), integer()}].
gain_to_val([], Acc) -> Acc;
gain_to_val([Gain | Rest], Acc) ->
    case gain_to_val(Gain) of
        New = {_, _} ->
            gain_to_val(Rest, [New | Acc]);
        New = [_ | _] ->
            gain_to_val(Rest, New ++ Acc);
        _ ->
            gain_to_val(Rest, Acc)
    end.

gain_to_val([]) -> [];
gain_to_val(GainList = [#gain{} | _]) ->
    gain_to_val(GainList, []);
gain_to_val(#gain{label = items}) ->
    false;
gain_to_val(#loss{}) ->
    false;
gain_to_val(#gain{label = Label, val = Val}) ->
    Code = item_data:assets_atom2code(Label),
    case Code > 0 of
        true ->
            {Code, Val};
        false ->
            item_to_val(Val, [])
    end;
gain_to_val(Unknow) ->
    ?ERR("错误的奖励结构,无法解析[~w]",[Unknow]),
    false.

%% @doc 道具转成二元KV结构
item_to_val(Items) ->
    item_to_val(Items, []).
item_to_val([H = {_BaseId, _Val} | Rest], Acc) ->
    item_to_val(Rest, [H | Acc]);
item_to_val([{BaseId, _Bind, Val} | Rest], Acc) ->
    item_to_val(Rest, [{BaseId, Val} | Acc]);
item_to_val([#item{base_id = BaseId, quantity = Val} | Rest], Acc) ->
    item_to_val(Rest, [{BaseId, Val} | Acc]);
item_to_val(#item{base_id = BaseId, quantity = Val}, Acc) ->
    [{BaseId, Val} | Acc];
item_to_val([_ | Rest], Acc) ->
    item_to_val(Rest, Acc);
item_to_val({BaseId, Val}, Acc) ->
    [{BaseId, Val} | Acc];
item_to_val({BaseId, _, Val}, Acc) ->
    [{BaseId, Val} | Acc];
item_to_val(_, Acc) ->
    Acc.

%% @doc 损益数据信息格式
-spec gain_text(GL :: [GorL], Role) -> Text when
        GorL :: #gain{} | #loss{}, Role :: #role{}, Text :: binary().
gain_text(L, Role) ->
    Opts = #gain_loss_opts{gain_tag = ?gain_tag, loss_tag = ?loss_tag},
    gain_text(L, Opts, Role).

gain_text(#gain{val = 0}, _Opts, _Role) -> <<>>;
gain_text(#loss{val = 0}, _Opts, _Role) -> <<>>;
gain_text(#gain{val = []}, _Opts, _Role) -> <<>>;
gain_text(#loss{val = []}, _Opts, _Role) -> <<>>;

gain_text(#gain{label = item, val = Val}, Opts, Role) ->
    item_str(Val, Opts, Role);
gain_text(#loss{label = item, val = Val}, Opts, Role) ->
    item_str(Val, Opts, Role);
gain_text(#gain{label = items, val = Val}, Opts, Role) ->
    item_str(Val, Opts, Role);
gain_text(#gain{label = items_to_bag, val = Val}, Opts, Role) ->
    item_str(Val, Opts, Role);
gain_text(#gain{label = item_base_id, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#loss{label = item_base_id, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = items_to_partner_bag, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = item_base_id_to_bag, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = item_base_id_to_eqm_bag, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = item_base_id_to_home_bag, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = item_base_id_to_pet_bag, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = use_item, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = holiday_item, val = Val, flag = Flag}, Opts, Role) ->
    Items = to_items(Val, Flag),
    item_str(Items, Opts, Role);
gain_text(#gain{label = Label, val = Val}, _Opts, _Role) when is_atom(Label) andalso is_integer(Val) ->
    ?format_gain_text;
gain_text(#loss{label = Label, val = Val}, _Opts, _Role) when is_atom(Label) andalso is_integer(Val) ->
    ?format_loss_text;
gain_text(
    L,
    Opts = #gain_loss_opts{
        title = Title, gain_tag = GainTag, loss_tag = LossTag, order = Order, split_op_str = SplitOp
    }, Role
 ) when is_list(L) -> %% 损益格式组装
    case split_gl(L, [], []) of
        {[], []} -> <<>>;
        {GAcc, []} ->
            GainText = gain_text(GAcc, Opts, Role, <<>>),
            Tag = ?default_gain_tag(GainTag),
            ?BS("~ts~ts~ts", [Title, Tag, GainText]);
        {[], LAcc} ->
            LossText = gain_text(LAcc, Opts, Role, <<>>),
            Tag = ?default_loss_tag(LossTag),
            ?BS("~ts~ts~ts", [Title, Tag, LossText]);
        {GAcc, LAcc} ->
            GainText = gain_text(GAcc, Opts, Role, <<>>),
            LossText = gain_text(LAcc, Opts, Role, <<>>),
            GTag = ?default_gain_tag(GainTag),
            LTag = ?default_loss_tag(LossTag),
            Args =
                case Order of
                    gain ->
                        [Title, GTag, GainText, SplitOp, LTag, LossText];
                    loss ->
                        [Title, LTag, LossText, SplitOp, GTag, GainText]
                end,
            ?BS("~ts~ts~ts~ts~ts~ts", Args)
    end;
gain_text(Unknow, _Opts, Role) ->
    ?ERR("[~ts]未知的损益格式[Unknow:~w]", [Role#role.name, Unknow]),
    <<>>.

%% @doc 损益数据组装
gain_text([], _Opts, _Role, Acc) ->
    Acc;
gain_text([H | T], Opts = #gain_loss_opts{split_str = SplitStr}, Role, Acc) ->
    case gain_text(H, Opts, Role) of
        <<>> ->
            gain_text(T, Opts, Role, Acc);
        Bin when is_binary(Bin) ->
            NewAcc = case Acc of
                         <<>> ->
                             <<Bin/binary>>;
                         _ ->
                             <<Acc/binary, SplitStr/binary, Bin/binary>>
                     end,
            gain_text(T, Opts, Role, NewAcc);
        _False ->
            ?DEBUG("未知的损益格式[gl:~w][Err:~w]", [H, _False]),
            gain_text(T, Opts, Role, Acc)
    end;
gain_text(Unknow, _Opts, Role, _Acc) ->
    ?ERR("[~ts]未知的损益格式[Unknow:~w]", [Role#role.name, Unknow]),
    <<>>.

%% @doc 损益数据转换
-spec gain_to_items_assets(list()) -> {list(), list()}.
gain_to_items_assets(GL) ->
    do_gain_to_items_assets(GL, [], []).
do_gain_to_items_assets([], Items, Assets) ->
    {Items, Assets};
%% TODO: 伙伴
do_gain_to_items_assets([#gain{label = Label, val = Val} | T], Items, Assets) when is_integer(Val) ->
    case item_data:assets_atom2code(Label) of
        0 -> do_gain_to_items_assets(T, Items, Assets);
        Code -> do_gain_to_items_assets(T, Items, [{Code, Val}|Assets])
    end;
do_gain_to_items_assets([#gain{label = item_base_id, val = Val} | T], Items, Assets) ->
    do_gain_to_items_assets(T, Val ++ Items, Assets);
do_gain_to_items_assets([#gain{label = items, val = Val} | T], Items, Assets) ->
    do_gain_to_items_assets(T, Val ++ Items, Assets);
do_gain_to_items_assets([#gain{label = items_to_partner_bag, val = Val} | T], Items, Assets) ->
    do_gain_to_items_assets(T, Val ++ Items, Assets);
do_gain_to_items_assets([_ | T], Items, Assets) ->
    do_gain_to_items_assets(T, Items, Assets).

%% @doc 返回客户端需要的格式,用于 战斗结算的协议
-spec gain_to_cli_drop(#gain_loss_opts{}) -> [{integer(), integer(), integer(), integer(), integer()}].

gain_to_cli_drop(#gain_loss_opts{return_gl = Gain}) ->
    do_gain_to_cli_drop(Gain, []);
gain_to_cli_drop(Gain) when is_list(Gain) ->
    do_gain_to_cli_drop(Gain, []).

do_gain_to_cli_drop([], Result) -> Result;
do_gain_to_cli_drop([#loss{} | T], Result) ->
    do_gain_to_cli_drop(T, Result);
do_gain_to_cli_drop([#gain{label = partner, val = {PartnerBid, PartnerId, Lev}, move_to = MoveTo} | T], Result) ->
    do_gain_to_cli_drop(T, [{?partner_gain_id, Lev, PartnerBid, PartnerId, MoveTo} | Result]);
do_gain_to_cli_drop([#gain{label = Label, val = Val, move_to = MoveTo} | T], Result) when is_integer(Val) ->
    case item_data:assets_atom2code(Label) of
        0 -> do_gain_to_cli_drop(T, Result);
        Code -> do_gain_to_cli_drop(T, [{Code, 1, Val, 0, MoveTo}| Result])
    end;
do_gain_to_cli_drop([#gain{val = Val, move_to = MoveTo} | T], Result) when is_list(Val) ->
    Map = fun(#item{id = Id, base_id = Bid, bind = Bind, quantity = Num}) ->
                {Bid, Bind, Num, Id, MoveTo};
        ({Bid, Bind, Num}) ->
            %% 如果是伙伴碎片
            case item:attr(type, Bid) of
                ?item_type_partner_chip  -> {Bid, Bind, Num, 0, MoveTo};
                _ -> {Bid, Bind, Num, 0, MoveTo}
            end
    end,
    Add = lists:map(Map, Val),
    do_gain_to_cli_drop(T, Add ++ Result);
do_gain_to_cli_drop([#gain{label = use_item, val = {Bid, Bind, Num}, move_to = MoveTo} | T], Result) ->
    case gift_data:get_week_reward(Bid) of
        [{NewBid, NewNum} | _] ->
            do_gain_to_cli_drop(T, [{NewBid, Bind, NewNum, 0, MoveTo} | Result]);
        _ ->
            do_gain_to_cli_drop(T, [{Bid, Bind, Num, 0, MoveTo} | Result])
    end;
do_gain_to_cli_drop([#gain{label = holiday_item, val = {Bid, Bind, Num}, move_to = MoveTo} | T], Result) ->
    do_gain_to_cli_drop(T, [{Bid, Bind, Num, 0, MoveTo} | Result]);
do_gain_to_cli_drop([#gain{label = holiday_item, val = {Bid, Num}, move_to = MoveTo} | T], Result) ->
    do_gain_to_cli_drop(T, [{Bid, 1, Num, 0, MoveTo} | Result]);
do_gain_to_cli_drop([#gain{label = Label, val = Val} | T], Result) ->
    ?ERR("gain to cli drop error ~w,~w",[Label, Val]),
    do_gain_to_cli_drop(T, Result).

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 拆分损益类别
split_gl([], GainAcc, LossAcc) ->
    {lists:reverse(GainAcc), lists:reverse(LossAcc)};
split_gl([L = #loss{} | Rest], GainAcc, LossAcc) ->
    split_gl(Rest, GainAcc, [L | LossAcc]);
split_gl([G = #gain{} | Rest], GainAcc, LossAcc) ->
    split_gl(Rest, [G | GainAcc], LossAcc);
split_gl([_ | Rest], GainAcc, LossAcc) ->
    split_gl(Rest, GainAcc, LossAcc).

%% @doc 产生一个物品
item_str([], _Opts, _Role) -> <<>>;
item_str(Item = #item{}, _Opts, _Role) ->
    ?BS("~ts", [color:format({item, Item})]);
item_str({bid, Bid, Num}, _Opts, _Role) ->
    ?BS("~ts", [color:format({item, {Bid, Num}})]);
item_str({_ItemId, 0}, _Opts, _Role) -> <<>>;
item_str({ItemId, Num}, _Opts, #role{p_bag = PBag}) when is_integer(ItemId) ->
    case package:find(by_id, ItemId, PBag) of
        [#item{base_id = Bid}] ->
            ?BS("~ts", [color:format({item, {Bid, Num}})]);
        _ -> <<>>
    end;
item_str(ItemId, _Opts, #role{p_bag = PBag}) when is_integer(ItemId) ->
    case package:find(by_id, ItemId, PBag) of
        [#item{base_id = Bid}] ->
            ?BS("~ts", [color:format({item, Bid})]);
        _ -> <<>>
    end;
item_str(Items, Opts, Role) when is_list(Items) ->
    item_str(Items, Opts, Role, <<>>);
item_str(_Unkown, _Opts, Role) ->
    ?ERR("[~ts]未知格式物品：~w", [Role#role.name, _Unkown]),
    <<>>.

item_str([], _Opts, _Role, Bin) -> Bin;
item_str([Item | T], Opts, Role, Bin) ->
    NewBin = case item_str(Item, Opts, Role) of
                 BinStr when <<>> =/= BinStr andalso is_binary(BinStr) ->
                     case Bin of
                         <<>> -> BinStr;
                         _ -> <<Bin/binary, ", ",  BinStr/binary>>
                     end;
                 _ -> Bin
             end,
    item_str(T, Opts, Role, NewBin).

%% @doc 拆分物品和资产
-spec split_assets_items(list()) -> {list(), list()}.
split_assets_items(List) ->
    do_split_assets_items(List, [], []).
do_split_assets_items([], Assets, Items) ->
    {Assets, Items};
do_split_assets_items([{Bid, Num} | T], Assets, Items) when Bid < 1000 ->
    NewAssets = list_util:keyadd(Bid, Num, Assets),
    do_split_assets_items(T, NewAssets, Items);
do_split_assets_items([{Bid, _, Num} | T], Assets, Items) when Bid < 1000 ->
    NewAssets = list_util:keyadd(Bid, Num, Assets),
    do_split_assets_items(T, NewAssets, Items);
do_split_assets_items([I | T], Assets, Items) ->
    do_split_assets_items(T, Assets, [I | Items]).

-spec split_exp_and_other(list()) -> {Exp::integer(), PartnerExp :: integer(), [{integer(), integer(), integer()}]}.

split_exp_and_other(List) ->
    do_split_exp_and_other(List, {0, 0, []}).

do_split_exp_and_other([], Result) -> Result;
do_split_exp_and_other([{?assets_exp, V} | T], {Exp, PartnerExp, Items}) ->
    do_split_exp_and_other(T, {Exp + V, PartnerExp, Items});
do_split_exp_and_other([{?assets_partner_exp, V} | T], {Exp, PartnerExp, Items}) ->
    do_split_exp_and_other(T, {Exp, PartnerExp + V, Items});
do_split_exp_and_other([{?assets_coin, V} | T], {Exp, PartnerExp, Items}) ->
    do_split_exp_and_other(T, {Exp, PartnerExp, [{?assets_coin, 1, V} | Items]});
do_split_exp_and_other([{?assets_gold, V} | T], {Exp, PartnerExp, Items}) ->
    do_split_exp_and_other(T, {Exp, PartnerExp, [{?assets_gold, 1, V} | Items]});
do_split_exp_and_other([H | T], {Exp, PartnerExp, Items}) ->
    do_split_exp_and_other(T, {Exp, PartnerExp, [H | Items]}).

%% @doc 资产转换
-spec to_assets(list()) -> list().
to_assets(L) ->
    to_assets(L, []).
to_assets([], L) ->
    L;
to_assets([{Atom,Val}|T], L) when is_atom(Atom) andalso is_integer(Val) andalso Val =/= 0 ->
    case item_data:assets_atom2code(Atom) of
        0 ->
            ?ERR("错误类型:atom:~w, val:~w", [Atom, Val]),
            to_assets(T, L);
        Code ->
            to_assets(T, [{Code,Val} | L])
    end;
to_assets([{Code, Val} | T], L) when is_integer(Code) andalso is_integer(Val) andalso Val =/= 0 andalso Code < 1000 ->
    to_assets(T, [{Code,Val} | L]);
to_assets([_|T], L) ->
    to_assets(T, L).


%% @doc 转换成物品
-spec to_items([tuple()], Flag :: atom()) -> [#item{}].
to_items(Items, Flag) ->
    to_items_(Items, Flag, []).

to_items_([], _Flag, L) ->
    L;
to_items_([I | Rest], Flag, L) ->
    AddItems = to_item(I, Flag),
    to_items_(Rest, Flag, AddItems ++ L);
to_items_(I, Flag, _L) ->
    to_item(I, Flag).

%% @doc 转换成物品
-spec to_item(tuple(), Flag :: atom()) -> [#item{}].
to_item({BaseId, Num}, Flag) ->
    to_item({BaseId, 1, Num, Flag}, Flag);
to_item({BaseId, Bind, Num}, Flag) ->
    to_item({BaseId, Bind, Num, Flag}, Flag);
to_item({BaseId, Bind, Num, SpecFlag}, Flag) ->
    case item:make(BaseId, Bind, Num, SpecFlag) of
        {ok, Items} ->
            Items;
        _ ->
            ?ERR("非法物品数据：BaseId:~w, Num:~w, SpecFlag:~w, Flag:~w", [BaseId, Num, SpecFlag, Flag]),
            []
    end;
to_item(Item = #item{}, _Flag) ->
    [Item];
to_item(I, Flag) ->
    ?ERR("非法物品数据[Item:~w][flag:~w]", [I, Flag]),
    [].

%% @doc 物品堆叠拆
item_split_by_overlap(L) ->
    item_split_by_overlap_(L, []).
item_split_by_overlap_([], L) -> 
    lists:reverse(L);
item_split_by_overlap_([{Bid, Num} | T], L) when is_integer(Bid) ->
    case item_data:assets_code2atom(Bid) of 
        undefined ->
            case item_data:get(Bid) of 
                #item_base{overlap = OverLap} when Num > OverLap ->
                    item_split_by_overlap_([{Bid, Num - OverLap} | T], [{Bid, OverLap} | L]);
                _ ->
                    item_split_by_overlap_(T, [{Bid, Num} | L]) 
            end;
        _ ->
            item_split_by_overlap_(T, [{Bid, Num} | L]) 
    end;
item_split_by_overlap_([{Bid, Bind, Num} | T], L) when is_integer(Bid) ->
    case item_data:assets_code2atom(Bid) of 
        undefined ->
            case item_data:get(Bid) of 
                #item_base{overlap = OverLap} when Num > OverLap ->
                    item_split_by_overlap_([{Bid, Bind, Num - OverLap} | T], [{Bid, Bind, OverLap} | L]);
                _ ->
                    item_split_by_overlap_(T, [{Bid, Bind, Num} | L]) 
            end;
        _ ->
            item_split_by_overlap_(T, [{Bid, Bind, Num} | L]) 
    end;
item_split_by_overlap_([G = #gain{label = item_base_id, val = List} | T], L) ->
    L1 = [G#gain{val = [I]} || I <- item_split_by_overlap(List)],
    item_split_by_overlap_(T, L1 ++ L);
item_split_by_overlap_([I | T], L) ->
    item_split_by_overlap_(T, [I | L]).

