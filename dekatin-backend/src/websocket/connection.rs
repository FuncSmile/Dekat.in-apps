use std::collections::HashMap;

use tokio::sync::{mpsc, RwLock};
use uuid::Uuid;

use crate::websocket::events::{PubSubEnvelope, ServerEvent};

const CLIENT_CHANNEL_CAPACITY: usize = 64;
const EARTH_RADIUS_METERS: f64 = 6_371_000.0;

/// Geographic area subscription registered by a connected WebSocket client.
#[derive(Debug, Clone)]
pub struct NearbySubscription {
    pub latitude: f64,
    pub longitude: f64,
    pub radius_meters: f64,
    pub category_id: Option<Uuid>,
}

struct ClientConnection {
    user_id: Uuid,
    _roles: Vec<String>,
    sender: mpsc::Sender<ServerEvent>,
    nearby_sub: Option<NearbySubscription>,
}

/// In-memory hub managing active WebSocket connections and targeted event fan-out.
pub struct WsHub {
    connections: RwLock<HashMap<Uuid, ClientConnection>>,
    allow_unverified_vendors_in_discovery: bool,
}

impl WsHub {
    pub fn new(allow_unverified_vendors_in_discovery: bool) -> Self {
        Self {
            connections: RwLock::new(HashMap::new()),
            allow_unverified_vendors_in_discovery,
        }
    }

    /// Register a newly authenticated WebSocket connection.
    pub async fn register(
        &self,
        user_id: Uuid,
        roles: Vec<String>,
    ) -> (Uuid, mpsc::Receiver<ServerEvent>) {
        let conn_id = Uuid::new_v4();
        let (sender, receiver) = mpsc::channel(CLIENT_CHANNEL_CAPACITY);

        let mut conns = self.connections.write().await;
        conns.insert(
            conn_id,
            ClientConnection {
                user_id,
                _roles: roles,
                sender,
                nearby_sub: None,
            },
        );

        (conn_id, receiver)
    }

    /// Remove a disconnected WebSocket connection.
    pub async fn unregister(&self, conn_id: Uuid) {
        let mut conns = self.connections.write().await;
        conns.remove(&conn_id);
    }

    /// Update or clear a client's nearby-vendor subscription.
    pub async fn set_nearby_subscription(&self, conn_id: Uuid, sub: Option<NearbySubscription>) {
        let mut conns = self.connections.write().await;
        if let Some(conn) = conns.get_mut(&conn_id) {
            conn.nearby_sub = sub;
        }
    }

    /// Dispatch a Redis Pub/Sub envelope strictly to authorized and matching subscribers.
    pub async fn dispatch_envelope(&self, envelope: PubSubEnvelope) {
        let conns = self.connections.read().await;

        match envelope {
            PubSubEnvelope::VendorLocationUpdated {
                vendor_id,
                business_name,
                category_id,
                is_verified,
                latitude,
                longitude,
                accuracy,
                updated_at,
            } => {
                if !is_verified && !self.allow_unverified_vendors_in_discovery {
                    return;
                }

                let event = ServerEvent::VendorLocationUpdated {
                    vendor_id,
                    business_name,
                    category_id,
                    latitude,
                    longitude,
                    accuracy,
                    updated_at,
                };

                for conn in conns.values() {
                    let Some(sub) = conn.nearby_sub.as_ref() else {
                        continue;
                    };

                    if let Some(filter_cat) = sub.category_id {
                        if filter_cat != category_id {
                            continue;
                        }
                    }

                    let distance =
                        haversine_meters(sub.latitude, sub.longitude, latitude, longitude);
                    if distance <= sub.radius_meters {
                        let _ = conn.sender.try_send(event.clone());
                    }
                }
            }
            PubSubEnvelope::VendorStatusChanged {
                vendor_id,
                is_verified,
                availability_status,
                updated_at,
            } => {
                if !is_verified && !self.allow_unverified_vendors_in_discovery {
                    return;
                }

                let event = ServerEvent::VendorStatusChanged {
                    vendor_id,
                    availability_status,
                    updated_at,
                };

                for conn in conns.values() {
                    if conn.nearby_sub.is_some() {
                        let _ = conn.sender.try_send(event.clone());
                    }
                }
            }
            PubSubEnvelope::UserDirectEvent { user_id, event } => {
                for conn in conns.values() {
                    if conn.user_id == user_id {
                        let _ = conn.sender.try_send(event.clone());
                    }
                }
            }
        }
    }
}

/// Compute great-circle distance in meters between two WGS 84 coordinates.
pub fn haversine_meters(lat1: f64, lon1: f64, lat2: f64, lon2: f64) -> f64 {
    let d_lat = (lat2 - lat1).to_radians();
    let d_lon = (lon2 - lon1).to_radians();
    let lat1_rad = lat1.to_radians();
    let lat2_rad = lat2.to_radians();

    let a =
        (d_lat / 2.0).sin().powi(2) + lat1_rad.cos() * lat2_rad.cos() * (d_lon / 2.0).sin().powi(2);
    let c = 2.0 * a.sqrt().atan2((1.0 - a).sqrt());

    EARTH_RADIUS_METERS * c
}

#[cfg(test)]
mod tests {
    use chrono::Utc;

    use super::*;

    #[test]
    fn haversine_distance_is_accurate() {
        // Jakarta Monas to nearby point (~115m)
        let d = haversine_meters(-6.2000, 106.8166, -6.2010, 106.8170);
        assert!(d > 100.0 && d < 140.0, "unexpected distance: {d}");

        // Jakarta to Bandung (~110-130km)
        let far = haversine_meters(-6.2000, 106.8166, -6.9175, 107.6191);
        assert!(
            far > 100_000.0 && far < 140_000.0,
            "unexpected far distance: {far}"
        );
    }

    #[tokio::test]
    async fn dispatch_filters_by_radius_category_and_verification() {
        let hub = WsHub::new(false);
        let cat_food = Uuid::new_v4();
        let cat_drink = Uuid::new_v4();

        let (conn_in, mut rx_in) = hub.register(Uuid::new_v4(), vec!["CUSTOMER".into()]).await;
        hub.set_nearby_subscription(
            conn_in,
            Some(NearbySubscription {
                latitude: -6.2000,
                longitude: 106.8166,
                radius_meters: 500.0,
                category_id: Some(cat_food),
            }),
        )
        .await;

        let (conn_far, mut rx_far) = hub.register(Uuid::new_v4(), vec!["CUSTOMER".into()]).await;
        hub.set_nearby_subscription(
            conn_far,
            Some(NearbySubscription {
                latitude: -6.9175,
                longitude: 107.6191,
                radius_meters: 1000.0,
                category_id: None,
            }),
        )
        .await;

        let (conn_cat, mut rx_cat) = hub.register(Uuid::new_v4(), vec!["CUSTOMER".into()]).await;
        hub.set_nearby_subscription(
            conn_cat,
            Some(NearbySubscription {
                latitude: -6.2000,
                longitude: 106.8166,
                radius_meters: 500.0,
                category_id: Some(cat_drink),
            }),
        )
        .await;

        let (_, mut rx_unsub) = hub.register(Uuid::new_v4(), vec!["CUSTOMER".into()]).await;

        // Unverified vendor must NOT be dispatched when allow_unverified == false
        hub.dispatch_envelope(PubSubEnvelope::VendorLocationUpdated {
            vendor_id: Uuid::new_v4(),
            business_name: "Unverified".into(),
            category_id: cat_food,
            is_verified: false,
            latitude: -6.2005,
            longitude: 106.8168,
            accuracy: Some(5.0),
            updated_at: Utc::now(),
        })
        .await;
        assert!(rx_in.try_recv().is_err());

        // Verified vendor inside radius & matching category goes ONLY to conn_in
        hub.dispatch_envelope(PubSubEnvelope::VendorLocationUpdated {
            vendor_id: Uuid::new_v4(),
            business_name: "Verified Bakso".into(),
            category_id: cat_food,
            is_verified: true,
            latitude: -6.2005,
            longitude: 106.8168,
            accuracy: Some(5.0),
            updated_at: Utc::now(),
        })
        .await;
        assert!(rx_in.try_recv().is_ok());
        assert!(rx_far.try_recv().is_err());
        assert!(rx_cat.try_recv().is_err());
        assert!(rx_unsub.try_recv().is_err());
    }
}
