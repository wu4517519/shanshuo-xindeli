%%----------------------------------------------------
%% 地图
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-record(map_data, {
	id=10001
	,res_id=10001
	,back_res_id=0
	,name="史莱克城"
	,width=4096
	,height=3072
	,max_pre_layer=20
	,res_w=4096
	,res_h=3072
	,back_res_w=0
	,back_res_h=0
	,back_res_x=0
	,back_res_y=0
	,tile_type=1
	,tile_w=30
	,tile_h=30
	,tile_angle=0
	,rows=103
	,cols=137
	,fill_type=2
	,map_mod=0
	,start_type=1
	,map_type=0
    ,unit_list=[]
    ,walkable=[]
    ,tile_res_list=[]
    ,tile_res_info=[]
}).

-record(unit_data, {
        id = 0
        ,bid = 1001
        ,name = ""
        ,x = 0
        ,y = 0
        ,tx = 0
        ,ty = 0
        ,dir = 0
        ,type = 0
        ,layer = 0
    }).
