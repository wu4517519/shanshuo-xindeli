%%----------------------------------------------------
%% 触发礼包 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_278).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(27800, cli, {}) ->
    {ok, <<2:32, 27800:16>>};

pack(27800, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_price:32, V1_charge_id:32, V1_limit_type:8, V1_buy_num:32, V1_limit_num:32, V1_original_price:32, (protocol:pack(string, V1_res_name))/binary, V1_rank:32, V1_icon:32, V1_end_time:32, (length(V1_award_list)):16, (list_to_binary([<<V2_item_id:32, V2_item_num:32>> || {V2_item_id, V2_item_num} <- V1_award_list]))/binary>> || {V1_id, V1_price, V1_charge_id, V1_limit_type, V1_buy_num, V1_limit_num, V1_original_price, V1_res_name, V1_rank, V1_icon, V1_end_time, V1_award_list} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27800:16, D_a_t_a/binary>>};

pack(27801, cli, {V0_package_id}) ->
    D_a_t_a = <<V0_package_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27801:16, D_a_t_a/binary>>};

pack(27801, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27801:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(27800, srv, _B0) ->
    {ok, {}};

unpack(27800, cli, _B0) ->
    {V1_list, _B19} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_price, _B3} = protocol:uint32(_B2),
        {V2_charge_id, _B4} = protocol:uint32(_B3),
        {V2_limit_type, _B5} = protocol:uint8(_B4),
        {V2_buy_num, _B6} = protocol:uint32(_B5),
        {V2_limit_num, _B7} = protocol:uint32(_B6),
        {V2_original_price, _B8} = protocol:uint32(_B7),
        {V2_res_name, _B9} = protocol:string(_B8),
        {V2_rank, _B10} = protocol:uint32(_B9),
        {V2_icon, _B11} = protocol:uint32(_B10),
        {V2_end_time, _B12} = protocol:uint32(_B11),
        {V2_award_list, _B17} = protocol:array(_B12, fun(_B13) ->
            {V3_item_id, _B14} = protocol:uint32(_B13),
            {V3_item_num, _B15} = protocol:uint32(_B14),
            {{V3_item_id, V3_item_num}, _B15}
        end),
        {{V2_id, V2_price, V2_charge_id, V2_limit_type, V2_buy_num, V2_limit_num, V2_original_price, V2_res_name, V2_rank, V2_icon, V2_end_time, V2_award_list}, _B17}
    end),
    {ok, {V1_list}};

unpack(27801, srv, _B0) ->
    {V1_package_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_package_id}};

unpack(27801, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
