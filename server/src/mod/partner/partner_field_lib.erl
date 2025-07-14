%%----------------------------------------------------
%% 伙伴助阵
%%
%% @author 
%%----------------------------------------------------
-module(partner_field_lib).
-export([
    get_field/1
    ,get_field_partners/1
    ,get_field_attr/1
    ,set_partner_field/2
    ,calc_attr/1
    ,login/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").

%% 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{partner_bag = PB = #partner_bag{partner_list = List}}) ->
    FieldIds = partner_field_lib:get_field_partners(Role),
    OthePartners = [P|| P = #partner{id = IdT} <- List, lists:member(IdT, FieldIds) == false],
    NewPartners = [partner_lib:calc_attr(Role, partner_lib:get_partner(Role, Id))|| Id <- FieldIds],
    Role#role{partner_bag = PB#partner_bag{partner_list = NewPartners ++ OthePartners}}.

%% @doc 获取助阵数据
-spec get_field(#role{}) -> list().
get_field(#role{partner_bag = #partner_bag{partner_field = PartnerField}}) ->
    PartnerField.

%% @doc 获取助阵英雄列表
-spec get_field_partners(#role{}) -> list().
get_field_partners(#role{partner_bag = #partner_bag{partner_field = #partner_field{fields = Fields}}}) ->
    [Id || {_, Id} <- Fields, Id =/= 0].

%% @doc 获取助阵属性加成
-spec get_field_attr(#role{}) -> list().
get_field_attr(Role) ->
    calc_attr(Role).

%% @doc 保存助阵数据
-spec set_partner_field(#role{}, pos_integer()) -> list().
set_partner_field(Role = #role{partner_bag = PBag}, PartnerField) ->
    Role#role{partner_bag = PBag#partner_bag{partner_field = PartnerField}}.

%% @doc 重新计算伙伴助阵属性加成
-spec calc_attr(#role{}) -> list().
calc_attr(Role) ->
    #partner_field{lev = Lev, fields = Fields} = get_field(Role),
    Attr1 = gen_attr(Role, Fields),
    Ratio = partner_field_data:get_lev_add_attr(Lev),
    [{Atom, util:ceil(Val + Val * Ratio * 0.001)} || {Atom, Val} <- Attr1].
gen_attr(Role, Fields) ->
    gen_attr(Role, Fields, []).
gen_attr(_Role, [], L) ->
    L;
gen_attr(Role, [{Pos, Id} | Fields], L) ->
    {Atom, Ratio, _, _} = partner_field_data:get_pos(Pos),
%%    Val0 = partner_lib:partnner_get_atom_attr(Role, Id, Atom),
    Val0 = partner_lib:get_power(Role, Id),
    Val = Val0 * Ratio * 0.0001,
    gen_attr(Role, Fields, [{Atom, Val} | L]).

